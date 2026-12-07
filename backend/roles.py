"""Los roles que se le pueden dar a un usuario, con sus permisos (decisiones 30 y 52)."""

import uuid
from collections.abc import Sequence
from typing import Any

from fastapi import APIRouter
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.db.modelos import Permiso, Rol, RolPermiso
from backend.usuarios import UsuariosEditar

rutas_de_roles = APIRouter(prefix="/empresas/{empresa_id}/roles")
rutas_de_permisos = APIRouter(prefix="/empresas/{empresa_id}/permisos")


def rol_a_json(rol: Rol, permisos: Sequence[str]) -> dict[str, Any]:
    return {
        "id": str(rol.id),
        "codigo": rol.codigo,
        "nombre": rol.nombre,
        "es_sistema": rol.es_sistema,
        "por_areas": rol.por_areas,
        "permisos": list(permisos),
    }


@rutas_de_roles.get("")
def listar_roles(sesion: UsuariosEditar) -> list[dict[str, Any]]:
    """Los activos, por nombre: los del sistema y los propios de la empresa de la ruta, que
    son los que deja ver la RLS (migración 0011)."""
    roles = sesion.scalars(select(Rol).where(Rol.activo).order_by(Rol.nombre)).all()
    permisos = permisos_por_rol(sesion, [rol.id for rol in roles])
    return [rol_a_json(rol, permisos.get(rol.id, [])) for rol in roles]


@rutas_de_permisos.get("")
def listar_permisos(sesion: UsuariosEditar) -> list[dict[str, str]]:
    """Todos los que puede llevar un rol, por código. Son de todas las empresas, como los
    roles del sistema."""
    permisos = sesion.scalars(select(Permiso).order_by(Permiso.codigo)).all()
    return [{"codigo": permiso.codigo, "nombre": permiso.nombre} for permiso in permisos]


def permisos_por_rol(sesion: Session, roles: Sequence[uuid.UUID]) -> dict[uuid.UUID, list[str]]:
    consulta = (
        select(RolPermiso.rol_id, Permiso.codigo)
        .join(Permiso, Permiso.id == RolPermiso.permiso_id)
        .where(RolPermiso.rol_id.in_(roles))
        .order_by(Permiso.codigo)
    )
    permisos: dict[uuid.UUID, list[str]] = {}
    for rol, codigo in sesion.execute(consulta):
        permisos.setdefault(rol, []).append(codigo)
    return permisos
