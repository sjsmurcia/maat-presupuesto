"""El catálogo de áreas de una empresa, con su área superior (decisiones 25 y 49)."""

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.db.modelos import Area
from backend.permisos import requiere_permiso

rutas_de_areas = APIRouter()


def area_a_json(area: Area) -> dict[str, Any]:
    superior = area.area_superior_id
    return {
        "id": str(area.id),
        "codigo": area.codigo,
        "nombre": area.nombre,
        "area_superior_id": str(superior) if superior is not None else None,
        "activa": area.activa,
    }


@rutas_de_areas.get("/empresas/{empresa_id}/areas")
def listar_areas(
    empresa_id: uuid.UUID, sesion: Annotated[Session, Depends(requiere_permiso())]
) -> list[dict[str, Any]]:
    """Leer el catálogo solo pide acceso a la empresa (decisión 52)."""
    consulta = select(Area).where(Area.empresa_id == empresa_id).order_by(Area.codigo)
    return [area_a_json(area) for area in sesion.scalars(consulta)]
