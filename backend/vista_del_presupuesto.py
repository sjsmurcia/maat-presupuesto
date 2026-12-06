"""La pantalla del presupuesto en una respuesta: líneas, subtotales, totales y el año anterior.

Todo se suma sobre las líneas que el usuario ve (decisión 52), siempre en Decimal. Las líneas
traen además sus ajustes aprobados y su vigente (decisión 118).
"""

import uuid
from collections.abc import Iterable, Mapping
from dataclasses import dataclass
from decimal import Decimal
from typing import Any

from fastapi import APIRouter
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from backend.ajustes import ajustes_aprobados_por_linea, lineas_por_clave, vigente_por_linea
from backend.auth import UsuarioActual
from backend.db.modelos import Ejercicio, Linea, Monto
from backend.ejercicios import PresupuestoVer, buscar_ejercicio, periodos_del_ejercicio
from backend.lineas import (
    CERO,
    areas_visibles,
    dinero_a_texto,
    doce_meses,
    linea_a_json,
    lineas_del_ejercicio,
    montos_por_linea,
)
from backend.periodos import periodos_a_json
from presupuesto.meses import MESES

# Una línea es la misma de un año a otro si coinciden cuenta, descripción y área (decisión 36).
Clave = tuple[str, str, uuid.UUID]
Periodos = list[tuple[int, int]]

rutas_de_la_vista = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/presupuesto")


@dataclass(frozen=True)
class AjustesYVigente:
    """Lo que cada línea muestra junto a su original (decisión 118)."""

    aprobados: Mapping[uuid.UUID, list[dict[str, Any]]]
    vigente: Mapping[uuid.UUID, list[Decimal]]


@rutas_de_la_vista.get("")
def ver_presupuesto(
    empresa_id: uuid.UUID, anio: int, usuario: UsuarioActual, sesion: PresupuestoVer
) -> dict[str, Any]:
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    periodos = periodos_del_ejercicio(sesion, ejercicio)
    areas = areas_visibles(sesion, usuario, empresa_id)
    lineas = lineas_del_ejercicio(sesion, ejercicio, areas)
    montos = montos_por_linea(sesion, [linea.id for linea in lineas])
    meses = {linea.id: doce_meses(montos[linea.id]) for linea in lineas}
    anterior = _totales_del_anio_anterior(sesion, empresa_id, anio, areas)
    ajustes = AjustesYVigente(
        ajustes_aprobados_por_linea(sesion, ejercicio),
        vigente_por_linea(sesion, ejercicio, lineas_por_clave(sesion, ejercicio)),
    )
    return {
        "ejercicio": {
            "anio": ejercicio.anio,
            "estado": ejercicio.estado,
            "ultimo_mes_cerrado": ejercicio.ultimo_mes_cerrado,
        },
        "periodos": periodos_a_json(periodos),
        "lineas": [
            _linea(linea, montos[linea.id], periodos, anterior, ajustes) for linea in lineas
        ],
        "cuentas": _cuentas(lineas, meses, periodos, anterior),
        "total": _bloque(_sumar_meses(meses.values()), periodos),
        "cifras": _cifras(lineas, meses),
    }


def _linea(
    linea: Linea, montos: Mapping[int, Decimal], periodos: Periodos,
    anterior: Mapping[Clave, Decimal] | None, ajustes: AjustesYVigente,
) -> dict[str, Any]:
    """Sus montos son el original; el vigente le suma los ajustes aprobados (decisión 118)."""
    clave = (linea.cuenta, linea.descripcion, linea.area_id)
    return {
        **linea_a_json(linea, montos),
        "por_periodo": _por_periodo(doce_meses(montos), periodos),
        "anterior": _texto_o_null(anterior.get(clave) if anterior is not None else None),
        "ajustes": ajustes.aprobados.get(linea.id, []),
        "vigente": _bloque(ajustes.vigente[linea.id], periodos),
    }


def _cuentas(
    lineas: list[Linea], meses: Mapping[uuid.UUID, list[Decimal]], periodos: Periodos,
    anterior: Mapping[Clave, Decimal] | None,
) -> list[dict[str, Any]]:
    """Un subtotal por cuenta; su anterior es la suma de esa cuenta en el año anterior.

    Una cuenta del año anterior sin líneas este año sale en cero, para que se note que falta.
    """
    por_cuenta: dict[str, list[list[Decimal]]] = {clave[0]: [] for clave in anterior or {}}
    for linea in lineas:
        por_cuenta.setdefault(linea.cuenta, []).append(meses[linea.id])
    return [
        {
            "cuenta": cuenta,
            **_bloque(_sumar_meses(por_cuenta[cuenta]), periodos),
            "anterior": _texto_o_null(_anterior_de_la_cuenta(anterior, cuenta)),
        }
        for cuenta in sorted(por_cuenta)
    ]


def _cifras(lineas: list[Linea], meses: Mapping[uuid.UUID, list[Decimal]]) -> dict[str, Any]:
    """Lo compartido es lo de las líneas con genérico (decisión 29)."""
    totales = {linea.id: sum(meses[linea.id], CERO) for linea in lineas}
    compartido = sum((totales[linea.id] for linea in lineas if linea.generico), CERO)
    return {
        "total": dinero_a_texto(sum(totales.values(), CERO)),
        "compartido": dinero_a_texto(compartido),
        "lineas": len(lineas),
        "cuentas": len({linea.cuenta for linea in lineas}),
        "responsables": len({linea.area_id for linea in lineas}),
    }


def _totales_del_anio_anterior(
    sesion: Session, empresa_id: uuid.UUID, anio: int, areas: list[uuid.UUID]
) -> dict[Clave, Decimal] | None:
    """El total de cada línea del año anterior, solo si ese ejercicio está aprobado (36)."""
    anterior = sesion.scalar(
        select(Ejercicio.id).where(
            Ejercicio.empresa_id == empresa_id, Ejercicio.anio == anio - 1,
            Ejercicio.estado == "APROBADO",
        )
    )
    if anterior is None:
        return None
    total = func.coalesce(func.sum(Monto.monto), CERO)
    consulta = (
        select(Linea.cuenta, Linea.descripcion, Linea.area_id, total)
        .outerjoin(Monto, Monto.linea_id == Linea.id)
        .where(Linea.ejercicio_id == anterior)
        .group_by(Linea.id)
    )
    if areas:
        consulta = consulta.where(Linea.area_id.in_(areas))
    return {(cuenta, desc, area): suma for cuenta, desc, area, suma in sesion.execute(consulta)}


def _anterior_de_la_cuenta(
    anterior: Mapping[Clave, Decimal] | None, cuenta: str
) -> Decimal | None:
    if anterior is None:
        return None
    return sum((suma for clave, suma in anterior.items() if clave[0] == cuenta), CERO)


def _bloque(meses: list[Decimal], periodos: Periodos) -> dict[str, Any]:
    return {
        "montos": [dinero_a_texto(monto) for monto in meses],
        "por_periodo": _por_periodo(meses, periodos),
        "total": dinero_a_texto(sum(meses, CERO)),
    }


def _sumar_meses(listas: Iterable[list[Decimal]]) -> list[Decimal]:
    """Mes a mes, la suma de varias listas de 12 montos."""
    columnas = list(listas)
    return [sum((meses[i] for meses in columnas), CERO) for i in range(MESES)]


def _por_periodo(meses: list[Decimal], periodos: Periodos) -> list[str]:
    """La suma de los meses de cada período, en el orden de los períodos."""
    return [dinero_a_texto(sum(meses[desde - 1 : hasta], CERO)) for desde, hasta in periodos]


def _texto_o_null(monto: Decimal | None) -> str | None:
    return dinero_a_texto(monto) if monto is not None else None
