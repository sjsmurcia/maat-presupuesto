"""Aprobar, rechazar o anular un ajuste: lo revisa otro usuario, con cuatro ojos (115 y 116).

Las tres bloquean el ejercicio, como el cierre: dos a la vez no ven el mismo vigente.
"""

import uuid
from datetime import UTC, datetime
from typing import Any

from fastapi import APIRouter
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.ajustes import (
    Motivo,
    PresupuestoAjustar,
    ajustes_a_json,
    al_dominio,
    clave_de_la_propuesta,
    codigos_de_las_areas,
    guardar_ajuste,
    lineas_por_clave,
    lineas_propuestas,
    movimientos_por_ajuste,
    validar_contra_el_vigente,
)
from backend.auth import UsuarioActual
from backend.db.modelos import Ajuste, Ejercicio, MovimientoDeAjuste
from backend.ejercicios import PresupuestoAprobar, buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import LineaPropuesta
from presupuesto.ajustes import ajuste_al_reves, validar_cuatro_ojos

rutas_de_la_aprobacion = APIRouter(
    prefix="/empresas/{empresa_id}/ejercicios/{anio}/ajustes/{ajuste_id}"
)


class ConMotivo(BaseModel):
    """El rechazo lleva su motivo (116), y la anulación el suyo, como todo ajuste (32)."""

    motivo: Motivo


@rutas_de_la_aprobacion.post("/aprobar")
def aprobar_ajuste(
    empresa_id: uuid.UUID, anio: int, ajuste_id: uuid.UUID, usuario: UsuarioActual,
    sesion: PresupuestoAprobar,
) -> dict[str, Any]:
    """Revisa otra vez sus meses y el vigente de ese día antes de cambiarlo (decisión 116).

    Si algo no pasa, la transacción se deshace entera, con las líneas nuevas que creó.
    """
    ejercicio = _ejercicio_bloqueado(sesion, empresa_id, anio)
    ajuste = _pendiente_de_otro(sesion, ejercicio, ajuste_id, usuario)
    movimientos = movimientos_por_ajuste(sesion, [ajuste.id])[ajuste.id]
    _crear_las_lineas_propuestas(sesion, ejercicio, ajuste, movimientos)
    lineas = lineas_por_clave(sesion, ejercicio)
    claves = {linea.id: clave for clave, linea in lineas.items()}
    validar_contra_el_vigente(sesion, ejercicio, lineas, al_dominio(ajuste, movimientos, claves))
    ajuste.estado = "APROBADO"
    ajuste.aprobado_por = usuario
    ajuste.aprobado_en = datetime.now(UTC)
    sesion.flush()
    return ajustes_a_json(sesion, [ajuste])[0]


@rutas_de_la_aprobacion.post("/rechazar")
def rechazar_ajuste(
    empresa_id: uuid.UUID, anio: int, ajuste_id: uuid.UUID, datos: ConMotivo,
    usuario: UsuarioActual, sesion: PresupuestoAprobar,
) -> dict[str, Any]:
    """Se rechaza completo y con su motivo: el vigente no cambia (decisiones 116 y 117)."""
    ejercicio = _ejercicio_bloqueado(sesion, empresa_id, anio)
    ajuste = _pendiente_de_otro(sesion, ejercicio, ajuste_id, usuario)
    ajuste.estado = "RECHAZADO"
    ajuste.rechazado_por = usuario
    ajuste.rechazado_en = datetime.now(UTC)
    ajuste.motivo_del_rechazo = datos.motivo
    sesion.flush()
    return ajustes_a_json(sesion, [ajuste])[0]


@rutas_de_la_aprobacion.post("/anular", status_code=201)
def anular_ajuste(
    empresa_id: uuid.UUID, anio: int, ajuste_id: uuid.UUID, datos: ConMotivo,
    usuario: UsuarioActual, sesion: PresupuestoAjustar,
) -> dict[str, Any]:
    """Registra el ajuste al revés, ligado al primero; pasa por la misma aprobación (115)."""
    ejercicio = _ejercicio_bloqueado(sesion, empresa_id, anio)
    ajuste = _buscar_ajuste(sesion, ejercicio, ajuste_id)
    _exigir_sin_anulacion(sesion, ajuste)
    lineas = lineas_por_clave(sesion, ejercicio)
    claves = {linea.id: clave for clave, linea in lineas.items()}
    movimientos = movimientos_por_ajuste(sesion, [ajuste.id])[ajuste.id]
    try:
        al_reves = ajuste_al_reves(al_dominio(ajuste, movimientos, claves))
    except ValueError as error:
        raise ErrorDeLaApi(409, str(error)) from error
    validar_contra_el_vigente(sesion, ejercicio, lineas, al_reves)
    return guardar_ajuste(sesion, ejercicio, al_reves, lineas, datos.motivo, usuario, ajuste.id)


def _crear_las_lineas_propuestas(
    sesion: Session, ejercicio: Ejercicio, ajuste: Ajuste, movimientos: list[MovimientoDeAjuste]
) -> None:
    """Nacen al aprobar, con original en cero, validadas otra vez como en la captura (114)."""
    propuestos = [movimiento for movimiento in movimientos if movimiento.linea_id is None]
    propuestas = [
        LineaPropuesta.model_validate(movimiento, from_attributes=True) for movimiento in propuestos
    ]
    codigos = codigos_de_las_areas(sesion, ejercicio)
    nuevas = lineas_propuestas(sesion, ejercicio, propuestas, codigos)
    for linea in nuevas.values():
        linea.creada_por_ajuste_id = ajuste.id
    sesion.add_all(nuevas.values())
    sesion.flush()
    for movimiento, propuesta in zip(propuestos, propuestas, strict=True):
        movimiento.linea_id = nuevas[clave_de_la_propuesta(propuesta, codigos)].id
    sesion.flush()


def _ejercicio_bloqueado(sesion: Session, empresa_id: uuid.UUID, anio: int) -> Ejercicio:
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    sesion.refresh(ejercicio, with_for_update=True)  # el segundo espera al primero
    return ejercicio


def _buscar_ajuste(sesion: Session, ejercicio: Ejercicio, ajuste_id: uuid.UUID) -> Ajuste:
    ajuste = sesion.scalar(
        select(Ajuste).where(Ajuste.id == ajuste_id, Ajuste.ejercicio_id == ejercicio.id)
    )
    if ajuste is None:
        raise ErrorDeLaApi(404, f"No existe el ajuste {ajuste_id} en el ejercicio {ejercicio.anio}")
    return ajuste


def _pendiente_de_otro(
    sesion: Session, ejercicio: Ejercicio, ajuste_id: uuid.UUID, usuario: uuid.UUID
) -> Ajuste:
    """Solo se aprueba o se rechaza uno pendiente, y no lo hace quien lo registró (116)."""
    ajuste = _buscar_ajuste(sesion, ejercicio, ajuste_id)
    if ajuste.estado != "PENDIENTE":
        mensaje = f"El ajuste ya está {ajuste.estado.lower()}: solo se revisa uno pendiente"
        raise ErrorDeLaApi(409, mensaje)
    try:
        validar_cuatro_ojos(str(ajuste.registrado_por), str(usuario))
    except ValueError as error:
        raise ErrorDeLaApi(403, str(error)) from error
    return ajuste


def _exigir_sin_anulacion(sesion: Session, ajuste: Ajuste) -> None:
    """Se anula una vez; si su anulación se rechaza, se puede registrar otra (decisión 115)."""
    viva = select(Ajuste.id).where(Ajuste.anula_id == ajuste.id, Ajuste.estado != "RECHAZADO")
    if sesion.scalar(viva) is not None:
        raise ErrorDeLaApi(409, "El ajuste ya tiene una anulación pendiente o aprobada")
