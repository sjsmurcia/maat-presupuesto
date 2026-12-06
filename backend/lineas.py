"""Las líneas de detalle del presupuesto con sus 12 meses (decisiones 6, 29, 35 y 56)."""

import uuid
from collections.abc import Callable, Mapping
from decimal import Decimal
from functools import partial
from typing import Annotated, Any

from fastapi import APIRouter
from pydantic import BaseModel, Field, StringConstraints
from sqlalchemy import delete, select, text
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.db.modelos import Area, Centro, Cuenta, Ejercicio, Linea, Monto
from backend.ejercicios import PresupuestoEditar, PresupuestoVer, buscar_ejercicio, exigir_borrador
from backend.errores import ErrorDeLaApi
from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import Naturaleza, recibe_presupuesto
from presupuesto.lineas import validar_generico
from presupuesto.meses import MESES, repartir_en_meses, validar_montos, validar_total
from presupuesto.real import CuentaDelCatalogo

CERO = Decimal("0.00")
TOTAL_O_MESES = "Manda el total del año o los 12 meses, uno de los dos"
Dinero = Annotated[Decimal, Field(max_digits=14, decimal_places=2)]
DoceMeses = Annotated[list[Dinero], Field(min_length=MESES, max_length=MESES)]
Descripcion = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200)]
# Las áreas de un acceso y, bajando por el árbol, sus sub-áreas (decisión 52).
SQL_AREAS_VISIBLES = text(
    "WITH RECURSIVE visibles(id) AS ("
    " SELECT aa.area_id FROM accesos_areas aa JOIN accesos a ON a.id = aa.acceso_id"
    " WHERE a.usuario_id = :u AND a.empresa_id = :e AND a.activo"
    " UNION SELECT hija.id FROM areas hija JOIN visibles v ON hija.area_superior_id = v.id"
    ") SELECT id FROM visibles"
)

rutas_de_lineas = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/lineas")


class LineaPropuesta(BaseModel):
    """Lo que identifica una línea nueva, en la captura o en un ajuste (decisiones 35 y 114)."""

    cuenta: str = Field(min_length=1, max_length=30)
    descripcion: Descripcion
    area_id: uuid.UUID
    generico: str | None = Field(default=None, min_length=1, max_length=30)


class LineaNueva(LineaPropuesta):
    total: Dinero | None = None
    montos: DoceMeses | None = None


class MontosNuevos(BaseModel):
    montos: DoceMeses


def doce_meses(montos: Mapping[int, Decimal]) -> list[Decimal]:
    """Los montos de enero a diciembre; un mes que no está vale cero."""
    return [montos.get(mes, CERO) for mes in range(1, MESES + 1)]


def linea_a_json(linea: Linea, montos: Mapping[int, Decimal]) -> dict[str, Any]:
    por_mes = doce_meses(montos)
    return {
        "id": str(linea.id),
        "cuenta": linea.cuenta,
        "descripcion": linea.descripcion,
        "area_id": str(linea.area_id),
        "generico": linea.generico,
        "montos": [dinero_a_texto(monto) for monto in por_mes],
        "total": dinero_a_texto(sum(por_mes, CERO)),
    }


def areas_visibles(
    sesion: Session, usuario_id: uuid.UUID, empresa_id: uuid.UUID
) -> list[uuid.UUID]:
    """Las áreas del acceso y sus sub-áreas; vacía si no tiene áreas y ve todas (52)."""
    return list(sesion.scalars(SQL_AREAS_VISIBLES, {"u": usuario_id, "e": empresa_id}))


def lineas_del_ejercicio(
    sesion: Session, ejercicio: Ejercicio, areas: list[uuid.UUID]
) -> list[Linea]:
    """Las líneas que se ven del ejercicio, por cuenta y descripción."""
    consulta = select(Linea).where(Linea.ejercicio_id == ejercicio.id)
    if areas:
        consulta = consulta.where(Linea.area_id.in_(areas))
    return list(sesion.scalars(consulta.order_by(Linea.cuenta, Linea.descripcion)))


@rutas_de_lineas.get("")
def listar_lineas(
    empresa_id: uuid.UUID, anio: int, usuario: UsuarioActual, sesion: PresupuestoVer
) -> list[dict[str, Any]]:
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    lineas = lineas_del_ejercicio(sesion, ejercicio, areas_visibles(sesion, usuario, empresa_id))
    montos = montos_por_linea(sesion, [linea.id for linea in lineas])
    return [linea_a_json(linea, montos[linea.id]) for linea in lineas]


@rutas_de_lineas.post("", status_code=201)
def crear_linea(
    empresa_id: uuid.UUID, anio: int, datos: LineaNueva, sesion: PresupuestoEditar
) -> dict[str, Any]:
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    montos = _montos_de(datos)
    validar_linea(sesion, empresa_id, ejercicio, datos)
    linea = Linea(
        empresa_id=empresa_id, ejercicio_id=ejercicio.id, cuenta=datos.cuenta,
        descripcion=datos.descripcion, area_id=datos.area_id, generico=datos.generico,
    )
    sesion.add(linea)
    sesion.flush()
    por_mes = dict(enumerate(montos, start=1))
    _guardar_montos(sesion, linea, por_mes)
    return linea_a_json(linea, por_mes)


@rutas_de_lineas.put("/{linea_id}/montos")
def reemplazar_montos(
    empresa_id: uuid.UUID, anio: int, linea_id: uuid.UUID, datos: MontosNuevos,
    sesion: PresupuestoEditar,
) -> dict[str, Any]:
    """Para mover meses después de capturar el total, mientras el ejercicio es borrador."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    linea = _buscar_linea(sesion, ejercicio, linea_id)
    _exigir(partial(validar_montos, datos.montos))
    por_mes = dict(enumerate(datos.montos, start=1))
    _guardar_montos(sesion, linea, por_mes)
    return linea_a_json(linea, por_mes)


@rutas_de_lineas.delete("/{linea_id}", status_code=204)
def borrar_linea(
    empresa_id: uuid.UUID, anio: int, linea_id: uuid.UUID, sesion: PresupuestoEditar
) -> None:
    """En borrador una línea se borra con sus montos (decisión 59); aprobado, ya no."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    linea = _buscar_linea(sesion, ejercicio, linea_id)
    sesion.execute(delete(Monto).where(Monto.linea_id == linea.id))
    sesion.delete(linea)
    sesion.flush()


def _buscar_linea(sesion: Session, ejercicio: Ejercicio, linea_id: uuid.UUID) -> Linea:
    linea = sesion.scalar(
        select(Linea).where(Linea.id == linea_id, Linea.ejercicio_id == ejercicio.id)
    )
    if linea is None:
        raise ErrorDeLaApi(404, f"No existe la línea {linea_id} en el ejercicio {ejercicio.anio}")
    return linea


def _guardar_montos(sesion: Session, linea: Linea, por_mes: Mapping[int, Decimal]) -> None:
    """Actualiza los meses que ya tiene la línea y agrega los que le faltan."""
    consulta = select(Monto).where(Monto.linea_id == linea.id)
    existentes = {monto.mes: monto for monto in sesion.scalars(consulta)}
    for mes, valor in por_mes.items():
        if mes in existentes:
            existentes[mes].monto = valor
        else:
            sesion.add(Monto(linea_id=linea.id, mes=mes, empresa_id=linea.empresa_id, monto=valor))
    sesion.flush()


def _montos_de(datos: LineaNueva) -> tuple[Decimal, ...]:
    """Con el total, los meses salen parejos (decisión 56); con los 12, quedan tal cual."""
    if (datos.total is None) == (datos.montos is None):
        raise ErrorDeLaApi(422, TOTAL_O_MESES)
    if datos.total is not None:
        _exigir(partial(validar_total, datos.total))
        return repartir_en_meses(datos.total)
    montos = tuple(datos.montos or ())
    _exigir(partial(validar_montos, montos))
    return montos


def _exigir(regla: Callable[[], None]) -> None:
    """Corre una regla del dominio, la misma de la importación: su ValueError es un 422."""
    try:
        regla()
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error


def validar_linea(
    sesion: Session, empresa_id: uuid.UUID, ejercicio: Ejercicio, datos: LineaPropuesta
) -> None:
    cuenta = _validar_cuenta(sesion, empresa_id, datos.cuenta)
    _validar_area(sesion, empresa_id, datos.area_id)
    _validar_generico(sesion, empresa_id, datos, cuenta)
    _validar_sin_repetir(sesion, ejercicio, datos)


def _validar_cuenta(sesion: Session, empresa_id: uuid.UUID, codigo: str) -> CuentaDelCatalogo:
    guardada = sesion.get(Cuenta, (empresa_id, codigo))
    if guardada is None:
        raise ErrorDeLaApi(422, f"La cuenta {codigo} no está en el catálogo")
    cuenta = CuentaDelCatalogo(
        Naturaleza(guardada.naturaleza), guardada.es_detalle, guardada.activa
    )
    if not recibe_presupuesto(cuenta.naturaleza, cuenta.es_detalle, cuenta.esta_activa):
        raise ErrorDeLaApi(422, f"La cuenta {codigo} no recibe presupuesto")
    return cuenta


def _validar_area(sesion: Session, empresa_id: uuid.UUID, area_id: uuid.UUID) -> None:
    area = sesion.get(Area, area_id)
    if area is None or area.empresa_id != empresa_id:
        raise ErrorDeLaApi(422, f"El área {area_id} no es de esta empresa")
    if not area.activa:  # decisión 58
        mensaje = f"El área {area.codigo} está inactiva: ya no recibe líneas nuevas"
        raise ErrorDeLaApi(422, mensaje)


def _validar_generico(
    sesion: Session, empresa_id: uuid.UUID, datos: LineaPropuesta, cuenta: CuentaDelCatalogo
) -> None:
    """Con las reglas del genérico de la importación (decisiones 29, 85 y 86)."""
    centro = sesion.get(Centro, (empresa_id, datos.generico)) if datos.generico else None
    activos = {centro.codigo: TipoCeco(centro.tipo)} if centro and centro.activo else {}
    _exigir(partial(validar_generico, datos.cuenta, cuenta, datos.generico, activos))


def _validar_sin_repetir(sesion: Session, ejercicio: Ejercicio, datos: LineaPropuesta) -> None:
    """Una línea repetida es un error (decisión 35): misma cuenta, descripción y responsable."""
    repetida = sesion.scalar(
        select(Linea.id).where(
            Linea.ejercicio_id == ejercicio.id, Linea.cuenta == datos.cuenta,
            Linea.descripcion == datos.descripcion, Linea.area_id == datos.area_id,
        )
    )
    if repetida is not None:
        raise ErrorDeLaApi(
            409,
            f"Ya hay una línea {datos.cuenta} «{datos.descripcion}» de esa área"
            f" en el ejercicio {ejercicio.anio}",
        )


def montos_por_linea(
    sesion: Session, ids: list[uuid.UUID]
) -> dict[uuid.UUID, dict[int, Decimal]]:
    por_linea: dict[uuid.UUID, dict[int, Decimal]] = {linea_id: {} for linea_id in ids}
    for monto in sesion.scalars(select(Monto).where(Monto.linea_id.in_(ids))):
        por_linea[monto.linea_id][monto.mes] = monto.monto
    return por_linea


def dinero_a_texto(monto: Decimal) -> str:
    """El dinero viaja como texto con 2 decimales, para no pasar nunca por un float."""
    return f"{monto:.2f}"
