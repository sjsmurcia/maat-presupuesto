"""Los centros por archivo, con plantilla, vista previa y todo o nada (decisiones 39 y 40)."""

import uuid
from collections.abc import Sequence
from typing import Any

from fastapi import APIRouter, Response, UploadFile
from fastapi.responses import JSONResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.archivo_de_los_catalogos import COLUMNAS_DE_CENTROS, leer_centros
from backend.cargas_del_real import errores_a_json, rechazo_del_archivo
from backend.catalogos_por_archivo import (
    CatalogoEditar,
    areas_de,
    areas_del_catalogo,
    descargar,
    juntar,
    leer_el_archivo,
)
from backend.centros import centro_a_json
from backend.db.modelos import Centro
from presupuesto.catalogos import CentroDelCatalogo, FilaDeCentro, buscar_errores_de_centros
from presupuesto.real import ErrorDeFila

rutas_de_los_centros_por_archivo = APIRouter(prefix="/empresas/{empresa_id}/centros")
rutas = rutas_de_los_centros_por_archivo


@rutas.get("/plantilla")
def descargar_la_plantilla_de_centros(empresa_id: uuid.UUID, sesion: CatalogoEditar) -> Response:
    return descargar(COLUMNAS_DE_CENTROS, "plantilla-centros.xlsx")


@rutas.post("/vista-previa")
def ver_vista_previa_de_centros(
    empresa_id: uuid.UUID, archivo: UploadFile, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Lo que entraría y todos los errores, sin guardar nada (decisión 40)."""
    filas, errores = _leer_los_centros(sesion, empresa_id, archivo)
    centros = [
        {"codigo": fila.codigo, "nombre": fila.nombre, "superior": fila.superior,
         "tipo": fila.tipo, "area": fila.area}
        for fila in filas
    ]
    return {"centros": centros, "errores": errores_a_json(errores)}


@rutas.post("/archivo", status_code=201, response_model=None)
def importar_centros(
    empresa_id: uuid.UUID, archivo: UploadFile, sesion: CatalogoEditar
) -> list[dict[str, Any]] | JSONResponse:
    """Entra entero o no entra (decisión 40), y no cambia ninguno de los que ya existen."""
    filas, errores = _leer_los_centros(sesion, empresa_id, archivo)
    if errores:
        return rechazo_del_archivo(errores)
    nuevos = _guardar_centros(sesion, empresa_id, filas)
    return [centro_a_json(centro) for centro in sorted(nuevos, key=lambda centro: centro.codigo)]


def _leer_los_centros(
    sesion: Session, empresa_id: uuid.UUID, archivo: UploadFile
) -> tuple[tuple[FilaDeCentro, ...], list[ErrorDeFila]]:
    """El área va por su código (decisión 49), como la escribe quien llena la plantilla."""
    filas, de_las_celdas = leer_el_archivo(archivo, leer_centros, "ningún centro")
    existentes = centros_del_catalogo(sesion, empresa_id)
    areas = areas_del_catalogo(sesion, empresa_id)
    return filas, juntar(de_las_celdas, buscar_errores_de_centros(filas, existentes, areas))


def centros_del_catalogo(sesion: Session, empresa_id: uuid.UUID) -> dict[str, CentroDelCatalogo]:
    """Cada centro por su código, activo o no, con el código de su área, para el dominio."""
    areas = {area.id: area.codigo for area in areas_de(sesion, empresa_id)}
    consulta = select(Centro).where(Centro.empresa_id == empresa_id)
    return {
        centro.codigo: CentroDelCatalogo(centro.codigo_superior, areas[centro.area_id], centro.activo)
        for centro in sesion.scalars(consulta)
    }


def _guardar_centros(
    sesion: Session, empresa_id: uuid.UUID, filas: Sequence[FilaDeCentro]
) -> list[Centro]:
    """Primero sin superior y después con él: así el orden de las filas no choca con la llave."""
    areas = {area.codigo: area.id for area in areas_de(sesion, empresa_id)}
    nuevos = [
        Centro(empresa_id=empresa_id, codigo=fila.codigo, nombre=fila.nombre, tipo=fila.tipo,
               area_id=areas[fila.area], activo=True)
        for fila in filas
    ]
    sesion.add_all(nuevos)
    sesion.flush()
    for centro, fila in zip(nuevos, filas, strict=True):
        centro.codigo_superior = fila.superior
    sesion.flush()
    return nuevos
