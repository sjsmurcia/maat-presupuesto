"""Los roles que se le pueden dar a un usuario, con sus permisos (decisiones 30 y 52)."""

import uuid
from collections.abc import Sequence
from typing import Any

from fastapi import APIRouter
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.catalogos_a_mano import Codigo, Nombre
from backend.db.modelos import Permiso, Rol, RolPermiso
from backend.errores import ErrorDeLaApi
from backend.usuarios import UsuariosEditar

# Si el código ya es de un rol del sistema o no, por qué no se repite: de otra empresa sí
# se puede (complemento de la 131, Jira MP-1, comentario 10381).
CODIGO_QUE_YA_EXISTE = {
    True: "El código {} es de un rol del sistema: elige otro",
    False: "Ya hay un rol con el código {} en esta empresa",
}

rutas_de_roles = APIRouter(prefix="/empresas/{empresa_id}/roles")
rutas_de_permisos = APIRouter(prefix="/empresas/{empresa_id}/permisos")


class RolNuevo(BaseModel):
    """El código lo escribe quien crea el rol, como en las cuentas y los centros."""

    codigo: Codigo
    nombre: Nombre
    por_areas: bool
    permisos: list[str]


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


@rutas_de_roles.post("", status_code=201)
def crear_rol(empresa_id: uuid.UUID, datos: RolNuevo, sesion: UsuariosEditar) -> dict[str, Any]:
    """Uno propio de la empresa de la ruta, que solo ve ella (complemento de la 131, Jira MP-1)."""
    _exigir_codigo_libre(sesion, datos.codigo)
    permisos = _ids_de_los_permisos(sesion, set(datos.permisos))
    rol = Rol(
        id=uuid.uuid4(), codigo=datos.codigo, nombre=datos.nombre, es_sistema=False, activo=True,
        por_areas=datos.por_areas, empresa_id=empresa_id,
    )
    sesion.add(rol)
    # Sin relationship, el flush no sabe que el rol va antes que sus permisos.
    sesion.flush()
    sesion.add_all(
        RolPermiso(id=uuid.uuid4(), rol_id=rol.id, permiso_id=permiso)
        for permiso in permisos.values()
    )
    sesion.flush()
    return rol_a_json(rol, sorted(permisos))


def _exigir_codigo_libre(sesion: Session, codigo: str) -> None:
    """Entre los del sistema y los de la empresa de la ruta, que son los que deja ver la RLS
    (0011): el de otra empresa no choca."""
    es_del_sistema = sesion.scalar(select(Rol.empresa_id.is_(None)).where(Rol.codigo == codigo))
    if es_del_sistema is not None:
        raise ErrorDeLaApi(409, CODIGO_QUE_YA_EXISTE[es_del_sistema].format(codigo))


def _ids_de_los_permisos(sesion: Session, codigos: set[str]) -> dict[str, uuid.UUID]:
    consulta = select(Permiso.codigo, Permiso.id).where(Permiso.codigo.in_(codigos))
    ids = {codigo: permiso for codigo, permiso in sesion.execute(consulta)}
    que_no_existen = sorted(codigos - ids.keys())
    if que_no_existen:
        raise ErrorDeLaApi(422, f"No existe el permiso {que_no_existen[0]}")
    return ids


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
