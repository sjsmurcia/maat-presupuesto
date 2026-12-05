"""Una versión de una base por archivo, con vista previa y todo o nada (decisiones 40 y 44)."""

import uuid
from dataclasses import dataclass
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Form, UploadFile
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session

from backend.archivo_de_la_base import leer_base
from backend.auth import UsuarioActual
from backend.bases import (
    SIN_VALORES,
    TODOS_CERO,
    ReglasEditar,
    buscar_base,
    centros_activos,
    errores_de_los_valores,
    guardar_vigencia,
    son_todos_cero,
    valores_a_json,
    vigencia_creada,
)
from backend.cargas_del_real import contenido_del_archivo, errores_a_json, rechazo_del_archivo
from backend.ejercicios import buscar_ejercicio, exigir_mes_abierto
from backend.errores import ErrorDeLaApi
from presupuesto.meses import MESES
from presupuesto.real import ErrorDeFila

rutas_de_las_bases_por_archivo = APIRouter(
    prefix="/empresas/{empresa_id}/ejercicios/{anio}/bases/{base_id}/vigencias"
)


@dataclass(frozen=True)
class BaseDelArchivo:
    valores: list[tuple[str, Decimal]]
    errores: tuple[ErrorDeFila, ...]


@rutas_de_las_bases_por_archivo.post("/vista-previa")
def ver_vista_previa_de_la_base(
    empresa_id: uuid.UUID, anio: int, base_id: uuid.UUID, archivo: UploadFile,
    sesion: ReglasEditar,
) -> dict[str, Any]:
    """Los valores que entrarían y todos los errores, sin guardar nada (decisión 40)."""
    buscar_ejercicio(sesion, empresa_id, anio)
    buscar_base(sesion, empresa_id, base_id)
    leida = _leer_la_base(sesion, empresa_id, archivo)
    valores = valores_a_json(sorted(leida.valores))  # por destino, como en la lista
    return {"valores": valores, "errores": errores_a_json(leida.errores)}


@rutas_de_las_bases_por_archivo.post("/archivo", status_code=201, response_model=None)
def cargar_la_base(
    empresa_id: uuid.UUID, anio: int, base_id: uuid.UUID,
    mes_desde: Annotated[int, Form(ge=1, le=MESES)], archivo: UploadFile,
    usuario: UsuarioActual, sesion: ReglasEditar,
) -> dict[str, Any] | JSONResponse:
    """Entra entera o no entra; la vigente del mismo mes queda reemplazada (decisión 79)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    base = buscar_base(sesion, empresa_id, base_id)
    exigir_mes_abierto(ejercicio, mes_desde)
    leida = _leer_la_base(sesion, empresa_id, archivo)
    if leida.errores:
        return rechazo_del_archivo(leida.errores)
    vigencia = guardar_vigencia(sesion, base, ejercicio, mes_desde, usuario, leida.valores)
    return vigencia_creada(sesion, vigencia, usuario, leida.valores)


def _leer_la_base(sesion: Session, empresa_id: uuid.UUID, archivo: UploadFile) -> BaseDelArchivo:
    """Junta los errores de las celdas y los de los destinos, en el orden de las filas."""
    try:
        filas, errores = leer_base(archivo.filename or "", contenido_del_archivo(archivo))
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error
    if not filas and not errores:
        raise ErrorDeLaApi(422, SIN_VALORES)
    valores = [(fila.destino, fila.valor) for fila in filas]
    centros = centros_activos(sesion, empresa_id)
    de_los_destinos = [
        ErrorDeFila(filas[posicion].numero, mensaje)
        for posicion, mensaje in errores_de_los_valores(valores, centros)
    ]
    juntos = sorted((*errores, *de_los_destinos), key=lambda error: error.fila)
    if not juntos and son_todos_cero(valores):
        raise ErrorDeLaApi(422, TODOS_CERO)
    return BaseDelArchivo(valores, tuple(juntos))
