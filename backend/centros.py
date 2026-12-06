"""El árbol de centros de una empresa, con su tipo y su área (decisiones 8, 9 y 10)."""

import uuid
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.db.modelos import Centro
from backend.permisos import requiere_permiso

rutas_de_centros = APIRouter()


def centro_a_json(centro: Centro) -> dict[str, Any]:
    return {
        "codigo": centro.codigo,
        "nombre": centro.nombre,
        "codigo_superior": centro.codigo_superior,
        "tipo": centro.tipo,
        "area_id": str(centro.area_id),
        "activo": centro.activo,
    }


@rutas_de_centros.get("/empresas/{empresa_id}/centros")
def listar_centros(
    empresa_id: uuid.UUID, sesion: Annotated[Session, Depends(requiere_permiso())]
) -> list[dict[str, Any]]:
    """Leer el catálogo solo pide acceso a la empresa (decisión 52)."""
    consulta = select(Centro).where(Centro.empresa_id == empresa_id).order_by(Centro.codigo)
    return [centro_a_json(centro) for centro in sesion.scalars(consulta)]
