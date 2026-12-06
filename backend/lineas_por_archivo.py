"""Las líneas del presupuesto por archivo, con plantilla, vista previa y todo o nada (35 y 40).

Cada archivo agrega sus líneas al borrador, así cada área manda el suyo.
"""

import uuid
from collections.abc import Sequence
from typing import Any

from fastapi import APIRouter, Response, UploadFile
from fastapi.responses import JSONResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.archivo_del_presupuesto import escribir_plantilla, leer_archivo_del_presupuesto
from backend.archivo_del_real import Celda
from backend.auth import UsuarioActual
from backend.cargas_del_real import (
    contenido_del_archivo,
    cuentas_del_catalogo,
    errores_a_json,
    rechazo_del_archivo,
)
from backend.db.modelos import Area, Centro, Ejercicio, Linea, Monto
from backend.ejercicios import (
    PresupuestoEditar,
    PresupuestoVer,
    buscar_ejercicio,
    ejercicio_anterior_aprobado,
    exigir_borrador,
)
from backend.errores import ErrorDeLaApi
from backend.lineas import (
    CERO,
    areas_visibles,
    dinero_a_texto,
    doce_meses,
    lineas_del_ejercicio,
    montos_por_linea,
)
from presupuesto.clasificacion import TipoCeco
from presupuesto.importacion import (
    Clave,
    FilaDelPresupuesto,
    LecturaDelPresupuesto,
    leer_presupuesto,
)
from presupuesto.real import ErrorDeFila

XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"

rutas_de_las_lineas_por_archivo = APIRouter(
    prefix="/empresas/{empresa_id}/ejercicios/{anio}/lineas"
)


@rutas_de_las_lineas_por_archivo.get("/plantilla")
def descargar_plantilla(
    empresa_id: uuid.UUID, anio: int, usuario: UsuarioActual, sesion: PresupuestoVer
) -> Response:
    """Trae llenas las líneas del año anterior aprobado de las áreas del usuario (36 y 67).

    Basta con ver el presupuesto: cada área prepara su archivo con ella (decisión 35).
    """
    buscar_ejercicio(sesion, empresa_id, anio)
    anterior = ejercicio_anterior_aprobado(sesion, empresa_id, anio)
    filas = [] if anterior is None else _filas_del_anterior(sesion, anterior, usuario)
    disposicion = {"Content-Disposition": f'attachment; filename="presupuesto-{anio}.xlsx"'}
    return Response(escribir_plantilla(filas), media_type=XLSX, headers=disposicion)


@rutas_de_las_lineas_por_archivo.post("/vista-previa")
def ver_vista_previa_de_las_lineas(
    empresa_id: uuid.UUID, anio: int, archivo: UploadFile, usuario: UsuarioActual,
    sesion: PresupuestoEditar,
) -> dict[str, Any]:
    """Cuántas líneas entrarían, su total y todos los errores, sin guardar nada (40)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    lectura = _leer_las_lineas(sesion, ejercicio, usuario, archivo)
    return {**_resumen(lectura.lineas), "errores": errores_a_json(lectura.errores)}


@rutas_de_las_lineas_por_archivo.post("/archivo", status_code=201, response_model=None)
def importar_lineas(
    empresa_id: uuid.UUID, anio: int, archivo: UploadFile, usuario: UsuarioActual,
    sesion: PresupuestoEditar,
) -> dict[str, Any] | JSONResponse:
    """Agrega las líneas al borrador: el archivo entra entero o no entra (decisión 40)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_borrador(ejercicio)
    lectura = _leer_las_lineas(sesion, ejercicio, usuario, archivo)
    if lectura.errores:
        return rechazo_del_archivo(lectura.errores)
    _guardar(sesion, ejercicio, lectura.lineas)
    return _resumen(lectura.lineas)


def _resumen(lineas: Sequence[FilaDelPresupuesto]) -> dict[str, Any]:
    total = sum((sum(fila.montos, CERO) for fila in lineas), CERO)
    return {"lineas": len(lineas), "total": dinero_a_texto(total)}


def _leer_las_lineas(
    sesion: Session, ejercicio: Ejercicio, usuario: uuid.UUID, archivo: UploadFile
) -> LecturaDelPresupuesto:
    """Junta los errores de las celdas, los del dominio y los de las áreas que no son suyas."""
    try:
        filas, de_las_celdas = leer_archivo_del_presupuesto(
            archivo.filename or "", contenido_del_archivo(archivo)
        )
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error
    if not filas and not de_las_celdas:
        raise ErrorDeLaApi(422, "El archivo no trae líneas, solo el encabezado")
    empresa_id = ejercicio.empresa_id
    areas = _areas_de_la_empresa(sesion, empresa_id)
    lectura = leer_presupuesto(
        filas, cuentas_del_catalogo(sesion, empresa_id), {a.codigo: a.activa for a in areas},
        _centros(sesion, empresa_id), _existentes(sesion, ejercicio),
    )
    suyas = _areas_del_usuario(sesion, usuario, empresa_id, areas)
    propias, ajenas = _separar_las_ajenas(lectura.lineas, suyas)
    errores = sorted((*de_las_celdas, *lectura.errores, *ajenas), key=lambda error: error.fila)
    return LecturaDelPresupuesto(propias, tuple(errores))


def _areas_del_usuario(
    sesion: Session, usuario: uuid.UUID, empresa_id: uuid.UUID, areas: Sequence[Area]
) -> set[str]:
    """Los códigos de sus áreas y sub-áreas; todas si su acceso no tiene áreas (52)."""
    visibles = set(areas_visibles(sesion, usuario, empresa_id))
    return {area.codigo for area in areas if not visibles or area.id in visibles}


def _separar_las_ajenas(
    lineas: Sequence[FilaDelPresupuesto], suyas: set[str]
) -> tuple[tuple[FilaDelPresupuesto, ...], list[ErrorDeFila]]:
    """Cada usuario importa solo las líneas de sus áreas: las otras son error de su fila."""
    ajenas = [
        ErrorDeFila(fila.numero, f"El área {fila.responsable} no es de tus áreas")
        for fila in lineas if fila.responsable not in suyas
    ]
    return tuple(fila for fila in lineas if fila.responsable in suyas), ajenas


def _guardar(sesion: Session, ejercicio: Ejercicio, lineas: Sequence[FilaDelPresupuesto]) -> None:
    """Cada línea con sus 12 meses, como la captura a mano (decisión 56)."""
    ids = {area.codigo: area.id for area in _areas_de_la_empresa(sesion, ejercicio.empresa_id)}
    nuevas = [
        (fila, Linea(
            empresa_id=ejercicio.empresa_id, ejercicio_id=ejercicio.id, cuenta=fila.cuenta,
            descripcion=fila.descripcion, area_id=ids[fila.responsable], generico=fila.generico,
        ))
        for fila in lineas
    ]
    sesion.add_all(linea for _, linea in nuevas)
    sesion.flush()
    sesion.add_all(
        Monto(linea_id=linea.id, mes=mes, empresa_id=linea.empresa_id, monto=monto)
        for fila, linea in nuevas
        for mes, monto in enumerate(fila.montos, start=1)
    )
    sesion.flush()


def _filas_del_anterior(
    sesion: Session, anterior: Ejercicio, usuario: uuid.UUID
) -> list[list[Celda]]:
    """Cada línea con el código de su responsable (decisión 49) y sus 12 meses."""
    lineas = lineas_del_ejercicio(
        sesion, anterior, areas_visibles(sesion, usuario, anterior.empresa_id)
    )
    montos = montos_por_linea(sesion, [linea.id for linea in lineas])
    codigos = {area.id: area.codigo for area in _areas_de_la_empresa(sesion, anterior.empresa_id)}
    return [
        [linea.cuenta, linea.descripcion, codigos[linea.area_id], linea.generico,
         *doce_meses(montos[linea.id])]
        for linea in lineas
    ]


def _areas_de_la_empresa(sesion: Session, empresa_id: uuid.UUID) -> list[Area]:
    return list(sesion.scalars(select(Area).where(Area.empresa_id == empresa_id)))


def _centros(sesion: Session, empresa_id: uuid.UUID) -> dict[str, TipoCeco]:
    """Los activos con su tipo: un centro inactivo no recibe (decisiones 74 y 86)."""
    consulta = select(Centro.codigo, Centro.tipo).where(
        Centro.empresa_id == empresa_id, Centro.activo
    )
    return {codigo: TipoCeco(tipo) for codigo, tipo in sesion.execute(consulta)}


def _existentes(sesion: Session, ejercicio: Ejercicio) -> frozenset[Clave]:
    """Las líneas que ya tiene el borrador, de todas las áreas, con el código del responsable."""
    consulta = (
        select(Linea.cuenta, Linea.descripcion, Area.codigo)
        .join(Area, Area.id == Linea.area_id)
        .where(Linea.ejercicio_id == ejercicio.id)
    )
    filas = sesion.execute(consulta)
    return frozenset((cuenta, descripcion, area) for cuenta, descripcion, area in filas)
