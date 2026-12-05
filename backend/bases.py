"""Las bases de reparto y sus versiones por ejercicio (decisiones 44, 79 y 87)."""

import uuid
from collections.abc import Sequence
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel, StringConstraints
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.db.modelos import BaseDeReparto, Ejercicio, Usuario, ValorDeBase, VigenciaDeBase
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.permisos import requiere_permiso

ReglasEditar = Annotated[Session, Depends(requiere_permiso("reglas.editar"))]
ReglasVer = Annotated[Session, Depends(requiere_permiso("reglas.editar", "tablero.ver"))]

rutas_de_las_bases = APIRouter(prefix="/empresas/{empresa_id}")


class BaseNueva(BaseModel):
    nombre: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]


@rutas_de_las_bases.get("/bases")
def listar_bases(empresa_id: uuid.UUID, anio: int, sesion: ReglasVer) -> list[dict[str, Any]]:
    """Cada base con sus versiones del ejercicio, vigentes y reemplazadas (decisión 79)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    versiones = _versiones_por_base(sesion, ejercicio)
    consulta = select(BaseDeReparto).where(BaseDeReparto.empresa_id == empresa_id)
    return [
        {"id": str(base.id), "nombre": base.nombre, "versiones": versiones.get(base.id, [])}
        for base in sesion.scalars(consulta.order_by(BaseDeReparto.nombre))
    ]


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
        "valores": [{"destino": destino, "valor": f"{valor:f}"} for destino, valor in valores],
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
