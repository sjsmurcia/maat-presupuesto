"""Los períodos con que la empresa agrupa la ejecución de un ejercicio (decisiones 33 y 57)."""

import uuid
from typing import Any

from fastapi import APIRouter
from pydantic import BaseModel
from sqlalchemy import delete
from sqlalchemy.orm import Session

from backend.db.modelos import Ejercicio, Periodo
from backend.ejercicios import (
    PresupuestoEditar,
    PresupuestoVer,
    buscar_ejercicio,
    exigir_borrador,
    periodos_del_ejercicio,
)
from backend.errores import ErrorDeLaApi
from presupuesto.meses import OpcionDePeriodo, periodos_de, validar_periodos

OPCION_O_PERIODOS = "Manda una opción rápida o los períodos, uno de los dos"

rutas_de_periodos = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/periodos")


class PeriodosNuevos(BaseModel):
    opcion: OpcionDePeriodo | None = None
    periodos: list[tuple[int, int]] | None = None


def periodos_a_json(periodos: list[tuple[int, int]]) -> list[dict[str, int]]:
    return [{"mes_desde": desde, "mes_hasta": hasta} for desde, hasta in periodos]


@rutas_de_periodos.get("")
def listar_periodos(
    empresa_id: uuid.UUID, anio: int, sesion: PresupuestoVer
) -> list[dict[str, int]]:
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    return periodos_a_json(periodos_del_ejercicio(sesion, ejercicio))


@rutas_de_periodos.put("")
def definir_periodos(
    empresa_id: uuid.UUID, anio: int, datos: PeriodosNuevos, sesion: PresupuestoEditar
) -> list[dict[str, Any]]:
    """Reemplaza los períodos del ejercicio; al aprobarlo quedan fijos (decisión 33)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    periodos = sorted(_periodos_de(datos))
    _reemplazar_periodos(sesion, ejercicio, periodos)
    return periodos_a_json(periodos)


def _periodos_de(datos: PeriodosNuevos) -> list[tuple[int, int]]:
    """Los de la opción rápida o los propios, ya validados por el dominio."""
    if (datos.opcion is None) == (datos.periodos is None):
        raise ErrorDeLaApi(422, OPCION_O_PERIODOS)
    periodos = list(periodos_de(datos.opcion) if datos.opcion else datos.periodos or [])
    try:
        validar_periodos(periodos)
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error
    return periodos


def _reemplazar_periodos(
    sesion: Session, ejercicio: Ejercicio, periodos: list[tuple[int, int]]
) -> None:
    sesion.execute(delete(Periodo).where(Periodo.ejercicio_id == ejercicio.id))
    sesion.add_all(
        Periodo(
            empresa_id=ejercicio.empresa_id, ejercicio_id=ejercicio.id,
            mes_desde=desde, mes_hasta=hasta,
        )
        for desde, hasta in periodos
    )
    sesion.flush()
