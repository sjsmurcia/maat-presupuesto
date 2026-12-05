"""Las rutas de los ejercicios: el año calendario del presupuesto de una empresa (55)."""

import uuid
from datetime import UTC, datetime
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.db.modelos import Ejercicio, Linea, Periodo
from backend.errores import ErrorDeLaApi
from backend.permisos import requiere_permiso
from presupuesto.meses import MESES, validar_periodos

PresupuestoVer = Annotated[Session, Depends(requiere_permiso("presupuesto.ver"))]
PresupuestoEditar = Annotated[Session, Depends(requiere_permiso("presupuesto.editar"))]
PresupuestoAprobar = Annotated[Session, Depends(requiere_permiso("presupuesto.aprobar"))]

rutas_de_ejercicios = APIRouter(prefix="/empresas/{empresa_id}/ejercicios")


class EjercicioNuevo(BaseModel):
    anio: int = Field(ge=2000, le=2100)


def ejercicio_a_json(ejercicio: Ejercicio) -> dict[str, Any]:
    return {
        "id": str(ejercicio.id),
        "anio": ejercicio.anio,
        "estado": ejercicio.estado,
        "ultimo_mes_cerrado": ejercicio.ultimo_mes_cerrado,
    }


def buscar_ejercicio(sesion: Session, empresa_id: uuid.UUID, anio: int) -> Ejercicio:
    ejercicio = sesion.scalar(
        select(Ejercicio).where(Ejercicio.empresa_id == empresa_id, Ejercicio.anio == anio)
    )
    if ejercicio is None:
        raise ErrorDeLaApi(404, f"No existe el ejercicio {anio}")
    return ejercicio


def ejercicio_anterior_aprobado(
    sesion: Session, empresa_id: uuid.UUID, anio: int
) -> Ejercicio | None:
    """El año anterior cuenta solo si su presupuesto está aprobado (decisión 36)."""
    return sesion.scalar(
        select(Ejercicio).where(
            Ejercicio.empresa_id == empresa_id, Ejercicio.anio == anio - 1,
            Ejercicio.estado == "APROBADO",
        )
    )


def periodos_del_ejercicio(sesion: Session, ejercicio: Ejercicio) -> list[tuple[int, int]]:
    """Los períodos guardados, como rangos (mes_desde, mes_hasta) en orden."""
    consulta = (
        select(Periodo.mes_desde, Periodo.mes_hasta)
        .where(Periodo.ejercicio_id == ejercicio.id)
        .order_by(Periodo.mes_desde)
    )
    return [(fila.mes_desde, fila.mes_hasta) for fila in sesion.execute(consulta)]


def exigir_borrador(ejercicio: Ejercicio) -> None:
    """Desde que se aprueba, el original ya no se edita (decisión 31)."""
    if ejercicio.estado != "BORRADOR":
        raise ErrorDeLaApi(
            409, f"El ejercicio {ejercicio.anio} ya está aprobado: lo que cambie entra como ajuste"
        )


def exigir_mes_abierto(ejercicio: Ejercicio, mes_desde: int) -> None:
    """Una versión de una regla o de una base vale desde un mes abierto (21, 46 y 79)."""
    if ejercicio.ultimo_mes_cerrado >= MESES:
        raise ErrorDeLaApi(
            409,
            f"El ejercicio {ejercicio.anio} tiene los 12 meses cerrados:"
            " ya no recibe versiones nuevas",
        )
    abierto = ejercicio.ultimo_mes_cerrado + 1
    if mes_desde < abierto:
        raise ErrorDeLaApi(
            422,
            f"El mes {mes_desde} ya está cerrado:"
            f" una versión nueva vale desde el mes abierto ({abierto})",
        )


@rutas_de_ejercicios.get("")
def listar_ejercicios(empresa_id: uuid.UUID, sesion: PresupuestoVer) -> list[dict[str, Any]]:
    consulta = select(Ejercicio).where(Ejercicio.empresa_id == empresa_id).order_by(Ejercicio.anio)
    return [ejercicio_a_json(ejercicio) for ejercicio in sesion.scalars(consulta)]


@rutas_de_ejercicios.post("", status_code=201)
def crear_ejercicio(
    empresa_id: uuid.UUID, datos: EjercicioNuevo, sesion: PresupuestoEditar
) -> dict[str, Any]:
    existente = sesion.scalar(
        select(Ejercicio.id).where(Ejercicio.empresa_id == empresa_id, Ejercicio.anio == datos.anio)
    )
    if existente is not None:
        raise ErrorDeLaApi(409, f"Ya existe el ejercicio {datos.anio}")
    ejercicio = Ejercicio(empresa_id=empresa_id, anio=datos.anio)
    sesion.add(ejercicio)
    sesion.flush()
    sesion.refresh(ejercicio)  # el estado y los meses cerrados salen de los valores de la base
    return ejercicio_a_json(ejercicio)


@rutas_de_ejercicios.post("/{anio}/aprobar")
def aprobar_ejercicio(
    empresa_id: uuid.UUID, anio: int, usuario: UsuarioActual, sesion: PresupuestoAprobar
) -> dict[str, Any]:
    """Se aprueba completo, una vez al año, y queda quién y cuándo (decisión 31)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    _validar_listo_para_aprobar(sesion, ejercicio)
    ejercicio.estado = "APROBADO"
    ejercicio.aprobado_por = usuario
    ejercicio.aprobado_en = datetime.now(UTC)
    sesion.flush()
    return ejercicio_a_json(ejercicio)


def _validar_listo_para_aprobar(sesion: Session, ejercicio: Ejercicio) -> None:
    """Hacen falta al menos una línea y los períodos bien definidos (decisión 60)."""
    una_linea = select(Linea.id).where(Linea.ejercicio_id == ejercicio.id).limit(1)
    if sesion.scalar(una_linea) is None:
        raise ErrorDeLaApi(422, f"No se puede aprobar el ejercicio {ejercicio.anio} sin líneas")
    try:
        validar_periodos(periodos_del_ejercicio(sesion, ejercicio))
    except ValueError as error:
        mensaje = f"No se puede aprobar el ejercicio {ejercicio.anio}. {error}"
        raise ErrorDeLaApi(422, mensaje) from error
