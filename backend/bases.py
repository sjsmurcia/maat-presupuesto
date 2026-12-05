"""Las bases de reparto y sus versiones por ejercicio (decisiones 44, 79, 84 y 87)."""

import uuid
from collections.abc import Iterable, Mapping, Sequence
from datetime import UTC, datetime
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field, StringConstraints
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.db.modelos import (
    BaseDeReparto, Centro, Ejercicio, Usuario, ValorDeBase, VigenciaDeBase,
)
from backend.ejercicios import buscar_ejercicio, exigir_mes_abierto
from backend.errores import ErrorDeLaApi
from backend.lineas import areas_visibles
from backend.permisos import requiere_permiso
from presupuesto.clasificacion import TipoCeco
from presupuesto.meses import MESES

ReglasEditar = Annotated[Session, Depends(requiere_permiso("reglas.editar"))]
ReglasVer = Annotated[Session, Depends(requiere_permiso("reglas.editar", "tablero.ver"))]
# De una regla, y por eso de una base, reciben solo estos (decisión 81).
RECEPTORES = frozenset({TipoCeco.ESPECIFICO, TipoCeco.INSTITUCIONAL})
NO_RECIBE = "no recibe: solo reciben los específicos y los institucionales"
SIN_VALORES = "La base necesita al menos un valor"
# Al cierre no habría con qué repartir (decisión 89).
TODOS_CERO = "Los valores de la base no pueden ser todos cero"

rutas_de_las_bases = APIRouter(prefix="/empresas/{empresa_id}")


class BaseNueva(BaseModel):
    nombre: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]


class ValorNuevo(BaseModel):
    destino: str = Field(min_length=1, max_length=30)
    valor: Decimal


class VigenciaNueva(BaseModel):
    mes_desde: int = Field(ge=1, le=MESES)
    valores: list[ValorNuevo]


@rutas_de_las_bases.get("/bases")
def listar_bases(
    empresa_id: uuid.UUID, anio: int, usuario: UsuarioActual, sesion: ReglasVer
) -> list[dict[str, Any]]:
    """Cada base con sus versiones del ejercicio, vigentes y reemplazadas (decisión 79).

    Cada uno ve las que incluyen a sus centros, con los valores de todos (decisiones 87 y 92 a 94).
    """
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    versiones = _versiones_por_base(sesion, ejercicio)
    visibles = centros_visibles(sesion, usuario, empresa_id)
    centros = centros_por_base(sesion, ejercicio)
    consulta = select(BaseDeReparto).where(BaseDeReparto.empresa_id == empresa_id)
    return [
        {"id": str(base.id), "nombre": base.nombre, "versiones": versiones.get(base.id, [])}
        for base in sesion.scalars(consulta.order_by(BaseDeReparto.nombre))
        if tiene_alguno_de(centros.get(base.id, set()), visibles)
    ]


def centros_visibles(
    sesion: Session, usuario: uuid.UUID, empresa_id: uuid.UUID
) -> frozenset[str] | None:
    """Los centros de las áreas del usuario y sus sub-áreas, como el año anterior (67).

    None si no tiene áreas y las ve todas: un conjunto vacío sería no ver nada.
    """
    areas = areas_visibles(sesion, usuario, empresa_id)
    if not areas:
        return None
    consulta = select(Centro.codigo).where(
        Centro.empresa_id == empresa_id, Centro.area_id.in_(areas)
    )
    return frozenset(sesion.scalars(consulta))


def tiene_alguno_de(centros: Iterable[str], visibles: frozenset[str] | None) -> bool:
    return visibles is None or not visibles.isdisjoint(centros)


def centros_por_base(sesion: Session, ejercicio: Ejercicio) -> dict[uuid.UUID, set[str]]:
    """Los centros que aparecen en las versiones vigentes de cada base, aun en cero (92 y 93)."""
    consulta = (
        select(VigenciaDeBase.base_id, ValorDeBase.centro)
        .join(ValorDeBase, ValorDeBase.vigencia_id == VigenciaDeBase.id)
        .where(
            VigenciaDeBase.ejercicio_id == ejercicio.id, VigenciaDeBase.reemplazada_en.is_(None)
        )
    )
    por_base: dict[uuid.UUID, set[str]] = {}
    for base_id, centro in sesion.execute(consulta):
        por_base.setdefault(base_id, set()).add(centro)
    return por_base


@rutas_de_las_bases.post("/bases", status_code=201)
def crear_base(empresa_id: uuid.UUID, datos: BaseNueva, sesion: ReglasEditar) -> dict[str, Any]:
    repetida = sesion.scalar(
        select(BaseDeReparto.id).where(
            BaseDeReparto.empresa_id == empresa_id, BaseDeReparto.nombre == datos.nombre
        )
    )
    if repetida is not None:
        raise ErrorDeLaApi(409, f"Ya hay una base «{datos.nombre}» en esta empresa")
    base = BaseDeReparto(empresa_id=empresa_id, nombre=datos.nombre)
    sesion.add(base)
    sesion.flush()
    return {"id": str(base.id), "nombre": base.nombre}


@rutas_de_las_bases.post("/ejercicios/{anio}/bases/{base_id}/vigencias", status_code=201)
def crear_vigencia(
    empresa_id: uuid.UUID, anio: int, base_id: uuid.UUID, datos: VigenciaNueva,
    usuario: UsuarioActual, sesion: ReglasEditar,
) -> dict[str, Any]:
    """Una versión nueva desde un mes; no toca las de los meses siguientes (decisión 84)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    base = buscar_base(sesion, empresa_id, base_id)
    exigir_mes_abierto(ejercicio, datos.mes_desde)
    valores = [(valor.destino, valor.valor) for valor in datos.valores]
    if not valores:
        raise ErrorDeLaApi(422, SIN_VALORES)
    errores = errores_de_los_valores(valores, centros_activos(sesion, empresa_id))
    if errores:
        raise ErrorDeLaApi(422, errores[0][1])
    if son_todos_cero(valores):
        raise ErrorDeLaApi(422, TODOS_CERO)
    vigencia = guardar_vigencia(sesion, base, ejercicio, datos.mes_desde, usuario, valores)
    return vigencia_creada(sesion, vigencia, usuario, valores)


def buscar_base(sesion: Session, empresa_id: uuid.UUID, base_id: uuid.UUID) -> BaseDeReparto:
    base = sesion.get(BaseDeReparto, base_id)
    if base is None or base.empresa_id != empresa_id:
        raise ErrorDeLaApi(404, f"No existe la base {base_id}")
    return base


def centros_activos(sesion: Session, empresa_id: uuid.UUID) -> dict[str, str]:
    """El tipo de cada centro activo: una versión nueva solo acepta activos (decisión 86)."""
    consulta = select(Centro.codigo, Centro.tipo).where(
        Centro.empresa_id == empresa_id, Centro.activo
    )
    return {fila.codigo: fila.tipo for fila in sesion.execute(consulta)}


def son_todos_cero(valores: Sequence[tuple[str, Decimal]]) -> bool:
    return all(valor == 0 for _, valor in valores)


def errores_de_los_valores(
    valores: Sequence[tuple[str, Decimal]], centros: Mapping[str, str]
) -> list[tuple[int, str]]:
    """La posición y el mensaje de cada valor que no puede entrar a la base."""
    errores: list[tuple[int, str]] = []
    vistos: set[str] = set()
    for posicion, (destino, valor) in enumerate(valores):
        mensaje = _error_del_valor(destino, valor, centros, vistos)
        if mensaje is not None:
            errores.append((posicion, mensaje))
        vistos.add(destino)
    return errores


def _error_del_valor(
    destino: str, valor: Decimal, centros: Mapping[str, str], vistos: set[str]
) -> str | None:
    if destino in vistos:
        return f"El destino {destino} está repetido"
    if valor < 0:
        return f"El valor de {destino} no puede ser negativo"
    return error_del_receptor(destino, centros)


def error_del_receptor(codigo: str, centros: Mapping[str, str]) -> str | None:
    """Recibe un centro activo (decisión 86), específico o institucional (decisión 81)."""
    if codigo not in centros:
        return f"El centro {codigo} no existe o está inactivo"
    if centros[codigo] not in RECEPTORES:
        return f"El centro {codigo} {NO_RECIBE}"
    return None


def guardar_vigencia(
    sesion: Session, base: BaseDeReparto, ejercicio: Ejercicio, mes_desde: int,
    usuario: uuid.UUID, valores: Sequence[tuple[str, Decimal]],
) -> VigenciaDeBase:
    """La vigente del mismo mes queda reemplazada en la misma transacción (decisión 79)."""
    anterior = sesion.scalar(
        select(VigenciaDeBase).where(
            VigenciaDeBase.base_id == base.id, VigenciaDeBase.ejercicio_id == ejercicio.id,
            VigenciaDeBase.mes_desde == mes_desde, VigenciaDeBase.reemplazada_en.is_(None),
        )
    )
    if anterior is not None:
        anterior.reemplazada_en = datetime.now(UTC)
        sesion.flush()  # la base deja una sola vigente por mes
    vigencia = VigenciaDeBase(
        empresa_id=base.empresa_id, base_id=base.id, ejercicio_id=ejercicio.id,
        mes_desde=mes_desde, creada_por=usuario,
    )
    sesion.add(vigencia)
    sesion.flush()
    sesion.add_all(
        ValorDeBase(
            vigencia_id=vigencia.id, centro=destino, empresa_id=base.empresa_id, valor=valor
        )
        for destino, valor in valores
    )
    sesion.flush()
    sesion.refresh(vigencia)  # la fecha de creación sale de la base
    return vigencia


def vigencia_creada(
    sesion: Session, vigencia: VigenciaDeBase, usuario: uuid.UUID,
    valores: Sequence[tuple[str, Decimal]],
) -> dict[str, Any]:
    """La respuesta de una versión recién creada, con los valores por destino como en la lista."""
    email = sesion.scalar(select(Usuario.email).where(Usuario.id == usuario))
    return vigencia_a_json(vigencia, email, sorted(valores))


def valores_a_json(valores: Sequence[tuple[str, Decimal]]) -> list[dict[str, str]]:
    """El valor como texto, con los decimales que tenga y sin notación científica."""
    return [{"destino": destino, "valor": f"{valor:f}"} for destino, valor in valores]


def vigencia_a_json(
    vigencia: VigenciaDeBase, creada_por: str | None, valores: Sequence[tuple[str, Decimal]]
) -> dict[str, Any]:
    reemplazada = vigencia.reemplazada_en
    return {
        "id": str(vigencia.id),
        "mes_desde": vigencia.mes_desde,
        "creada_por": creada_por,
        "creada_en": vigencia.creada_en.isoformat(),
        "reemplazada_en": reemplazada.isoformat() if reemplazada is not None else None,
        "valores": valores_a_json(valores),
    }


def _versiones_por_base(
    sesion: Session, ejercicio: Ejercicio
) -> dict[uuid.UUID, list[dict[str, Any]]]:
    """Por mes, y en el mismo mes la más nueva primero: la vigente."""
    consulta = (
        select(VigenciaDeBase, Usuario.email)
        .join(Usuario, Usuario.id == VigenciaDeBase.creada_por)
        .where(VigenciaDeBase.ejercicio_id == ejercicio.id)
        .order_by(VigenciaDeBase.mes_desde, VigenciaDeBase.creada_en.desc())
    )
    filas = sesion.execute(consulta).all()
    valores = _valores_por_vigencia(sesion, [vigencia.id for vigencia, _ in filas])
    por_base: dict[uuid.UUID, list[dict[str, Any]]] = {}
    for vigencia, email in filas:
        json = vigencia_a_json(vigencia, email, valores.get(vigencia.id, []))
        por_base.setdefault(vigencia.base_id, []).append(json)
    return por_base


def _valores_por_vigencia(
    sesion: Session, ids: list[uuid.UUID]
) -> dict[uuid.UUID, list[tuple[str, Decimal]]]:
    consulta = (
        select(ValorDeBase).where(ValorDeBase.vigencia_id.in_(ids)).order_by(ValorDeBase.centro)
    )
    por_vigencia: dict[uuid.UUID, list[tuple[str, Decimal]]] = {}
    for valor in sesion.scalars(consulta):
        por_vigencia.setdefault(valor.vigencia_id, []).append((valor.centro, valor.valor))
    return por_vigencia
