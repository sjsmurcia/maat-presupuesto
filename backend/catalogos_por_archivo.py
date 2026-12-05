"""Los catálogos por archivo, con plantilla, vista previa y todo o nada (decisiones 39 y 40)."""

import uuid
from collections.abc import Callable, Sequence
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Response, UploadFile
from fastapi.responses import JSONResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.archivo_de_los_catalogos import COLUMNAS_DE_AREAS, leer_areas, plantilla
from backend.areas import area_a_json
from backend.cargas_del_real import contenido_del_archivo, errores_a_json, rechazo_del_archivo
from backend.db.modelos import Area
from backend.errores import ErrorDeLaApi
from backend.permisos import requiere_permiso
from presupuesto.catalogos import AreaDelCatalogo, FilaDeArea, buscar_errores_de_areas
from presupuesto.real import ErrorDeFila

CatalogoEditar = Annotated[Session, Depends(requiere_permiso("catalogo.editar"))]
XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
type Lector[F] = Callable[[str, bytes], tuple[tuple[F, ...], tuple[ErrorDeFila, ...]]]

rutas_de_los_catalogos_por_archivo = APIRouter(prefix="/empresas/{empresa_id}")
rutas = rutas_de_los_catalogos_por_archivo


@rutas.get("/areas/plantilla")
def descargar_la_plantilla_de_areas(empresa_id: uuid.UUID, sesion: CatalogoEditar) -> Response:
    return descargar(COLUMNAS_DE_AREAS, "plantilla-areas.xlsx")


@rutas.post("/areas/vista-previa")
def ver_vista_previa_de_areas(
    empresa_id: uuid.UUID, archivo: UploadFile, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Lo que entraría y todos los errores, sin guardar nada (decisión 40)."""
    filas, errores = _leer_las_areas(sesion, empresa_id, archivo)
    areas = [
        {"codigo": fila.codigo, "nombre": fila.nombre, "superior": fila.superior} for fila in filas
    ]
    return {"areas": areas, "errores": errores_a_json(errores)}


@rutas.post("/areas/archivo", status_code=201, response_model=None)
def importar_areas(
    empresa_id: uuid.UUID, archivo: UploadFile, sesion: CatalogoEditar
) -> list[dict[str, Any]] | JSONResponse:
    """Entra entero o no entra (decisión 40), y no cambia ninguna de las que ya existen."""
    filas, errores = _leer_las_areas(sesion, empresa_id, archivo)
    if errores:
        return rechazo_del_archivo(errores)
    nuevas = _guardar_areas(sesion, empresa_id, filas)
    return [area_a_json(area) for area in sorted(nuevas, key=lambda area: area.codigo)]


def descargar(columnas: Sequence[str], nombre: str) -> Response:
    encabezados = {"Content-Disposition": f'attachment; filename="{nombre}"'}
    return Response(plantilla(columnas), media_type=XLSX, headers=encabezados)


def leer_el_archivo[F](
    archivo: UploadFile, leer: Lector[F], que_falta: str
) -> tuple[tuple[F, ...], tuple[ErrorDeFila, ...]]:
    """Las filas y los errores de sus celdas; un archivo que no se lee entero es un 422."""
    try:
        filas, errores = leer(archivo.filename or "", contenido_del_archivo(archivo))
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error
    if not filas and not errores:
        raise ErrorDeLaApi(422, f"El archivo no trae {que_falta}")
    return filas, errores


def juntar(*grupos: Sequence[ErrorDeFila]) -> list[ErrorDeFila]:
    """Los errores de las celdas y los del dominio, en el orden de las filas."""
    return sorted((error for grupo in grupos for error in grupo), key=lambda error: error.fila)


def areas_de(sesion: Session, empresa_id: uuid.UUID) -> list[Area]:
    return list(sesion.scalars(select(Area).where(Area.empresa_id == empresa_id)))


def areas_del_catalogo(sesion: Session, empresa_id: uuid.UUID) -> dict[str, AreaDelCatalogo]:
    """Cada área por su código, activa o no, con el código de su superior, para el dominio."""
    areas = areas_de(sesion, empresa_id)
    codigos = {area.id: area.codigo for area in areas}
    return {
        area.codigo: AreaDelCatalogo(
            area.nombre,
            codigos[area.area_superior_id] if area.area_superior_id is not None else None,
            area.activa,
        )
        for area in areas
    }


def _leer_las_areas(
    sesion: Session, empresa_id: uuid.UUID, archivo: UploadFile
) -> tuple[tuple[FilaDeArea, ...], list[ErrorDeFila]]:
    filas, de_las_celdas = leer_el_archivo(archivo, leer_areas, "ninguna área")
    existentes = areas_del_catalogo(sesion, empresa_id)
    return filas, juntar(de_las_celdas, buscar_errores_de_areas(filas, existentes))


def _guardar_areas(
    sesion: Session, empresa_id: uuid.UUID, filas: Sequence[FilaDeArea]
) -> list[Area]:
    """Primero sin superior y después con él: así el orden de las filas no choca con la llave."""
    ids = {area.codigo: area.id for area in areas_de(sesion, empresa_id)}
    nuevas = [
        Area(id=uuid.uuid4(), empresa_id=empresa_id, codigo=fila.codigo, nombre=fila.nombre,
             activa=True)
        for fila in filas
    ]
    sesion.add_all(nuevas)
    sesion.flush()
    ids |= {area.codigo: area.id for area in nuevas}
    for area, fila in zip(nuevas, filas, strict=True):
        area.area_superior_id = ids[fila.superior] if fila.superior is not None else None
    sesion.flush()
    return nuevas
