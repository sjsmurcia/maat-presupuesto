"""Los usuarios de una empresa: quién entra, con qué rol y qué áreas ve (decisiones 30 y 52)."""

import uuid
from collections.abc import Sequence
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.db.modelos import Acceso, AccesoArea, Rol, Usuario
from backend.permisos import requiere_permiso

UsuariosEditar = Annotated[Session, Depends(requiere_permiso("usuarios.editar"))]

rutas_de_usuarios = APIRouter(prefix="/empresas/{empresa_id}/usuarios")


def usuario_a_json(
    acceso: Acceso, email: str, rol: Rol, areas: Sequence[uuid.UUID]
) -> dict[str, Any]:
    """El usuario visto desde su acceso a la empresa: el rol y las áreas son de ese acceso."""
    return {
        "id": str(acceso.usuario_id),
        "email": email,
        "rol": {"id": str(rol.id), "codigo": rol.codigo, "nombre": rol.nombre},
        "areas": sorted(str(area) for area in areas) or None,  # sin áreas: ve todas (52)
        "activo": acceso.activo,
    }


@rutas_de_usuarios.get("")
def listar_usuarios(empresa_id: uuid.UUID, sesion: UsuariosEditar) -> list[dict[str, Any]]:
    """Los que tienen un acceso a la empresa, también los inactivos, por correo."""
    filas = sesion.execute(
        select(Acceso, Usuario.email, Rol)
        .join(Usuario, Usuario.id == Acceso.usuario_id)
        .join(Rol, Rol.id == Acceso.rol_id)
        .where(Acceso.empresa_id == empresa_id)
        .order_by(Usuario.email)
    ).all()
    areas = areas_por_acceso(sesion, [acceso.id for acceso, _, _ in filas])
    return [
        usuario_a_json(acceso, email, rol, areas.get(acceso.id, []))
        for acceso, email, rol in filas
    ]


def areas_por_acceso(
    sesion: Session, accesos: Sequence[uuid.UUID]
) -> dict[uuid.UUID, list[uuid.UUID]]:
    consulta = select(AccesoArea.acceso_id, AccesoArea.area_id).where(
        AccesoArea.acceso_id.in_(accesos)
    )
    areas: dict[uuid.UUID, list[uuid.UUID]] = {}
    for acceso, area in sesion.execute(consulta):
        areas.setdefault(acceso, []).append(area)
    return areas
