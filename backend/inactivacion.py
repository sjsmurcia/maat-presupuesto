"""Inactivar un área o un centro en vez de borrarlo (decisiones 39, 123 y 124)."""

import uuid
from collections.abc import Iterator
from contextlib import contextmanager
from typing import Any

from fastapi import APIRouter

from backend.areas import area_a_json
from backend.catalogos_por_archivo import CatalogoEditar, areas_del_catalogo
from backend.centros_por_archivo import centros_del_catalogo
from backend.db.modelos import Area
from backend.errores import ErrorDeLaApi
from presupuesto.inactivacion import validar_inactivacion_del_area

rutas_de_la_inactivacion = APIRouter(prefix="/empresas/{empresa_id}")
rutas = rutas_de_la_inactivacion


@rutas.post("/areas/{area_id}/inactivar")
def inactivar_area(
    empresa_id: uuid.UUID, area_id: uuid.UUID, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Sus líneas se quedan (decisión 58); sus centros y sus sub-áreas se inactivan antes (123)."""
    area = sesion.get(Area, area_id)
    if area is None or area.empresa_id != empresa_id:
        raise ErrorDeLaApi(404, f"No existe el área {area_id}")
    areas = areas_del_catalogo(sesion, empresa_id)
    with como_conflicto():
        validar_inactivacion_del_area(area.codigo, areas, centros_del_catalogo(sesion, empresa_id))
    area.activa = False
    sesion.flush()
    return area_a_json(area)


@contextmanager
def como_conflicto() -> Iterator[None]:
    """Lo que el dominio rechaza choca con el estado del catálogo: un 409 con su mensaje."""
    try:
        yield
    except ValueError as error:
        raise ErrorDeLaApi(409, str(error)) from error
