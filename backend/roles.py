"""Los roles que se le pueden dar a un usuario, con sus permisos (decisiones 30 y 52)."""

import uuid
from collections.abc import Iterable, Sequence
from typing import Any

from fastapi import APIRouter
from pydantic import BaseModel
from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from backend.catalogos_a_mano import Codigo, Nombre
from backend.db.modelos import Acceso, Permiso, Rol, RolPermiso
from backend.errores import ErrorDeLaApi
from backend.usuarios import ADMINISTRA, CREA_EMPRESAS, UsuariosEditar, queda_quien_administre

# Si el código ya es de un rol del sistema o no, por qué no se repite: de otra empresa sí
# se puede (complemento de la 131, Jira MP-1, comentario 10381).
CODIGO_QUE_YA_EXISTE = {
    True: "El código {} es de un rol del sistema: elige otro",
    False: "Ya hay un rol con el código {} en esta empresa",
}
# Si lo tiene un usuario o más: «por áreas» no cambia mientras el rol tenga accesos, activos
# o inactivos (complemento de la 131, Jira MP-1, comentario 10382).
POR_AREAS_CON_USUARIOS = {
    True: "El rol {} lo tiene 1 usuario: cámbiale el rol antes de cambiar si es por áreas",
    False: "El rol {} lo tienen {} usuarios: cámbiales el rol antes de cambiar si es por áreas",
}
# Los permisos que lleva solo un rol del sistema, y cuál: los roles viven en cada empresa, y
# uno propio que creara empresas pondría a la empresa por encima de las demás (decisión 135).
SOLO_DEL_SISTEMA = {CREA_EMPRESAS: "Administrador"}
SIN_QUIEN_ADMINISTRE = (
    "Sin este permiso, nadie administraría los usuarios de esta empresa: dale usuarios.editar"
    " a otro rol con usuarios activos antes"
)

rutas_de_roles = APIRouter(prefix="/empresas/{empresa_id}/roles")
rutas_de_permisos = APIRouter(prefix="/empresas/{empresa_id}/permisos")


class RolNuevo(BaseModel):
    """El código lo escribe quien crea el rol, como en las cuentas y los centros."""

    codigo: Codigo
    nombre: Nombre
    por_areas: bool
    permisos: list[str]


class CambiosDeRol(BaseModel):
    """Lo que no viene no cambia. El código no cambia nunca, como en las cuentas."""

    nombre: Nombre | None = None
    por_areas: bool | None = None
    permisos: list[str] | None = None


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
    _exigir_permisos_de_un_rol_propio(permisos.keys())
    rol = Rol(
        id=uuid.uuid4(), codigo=datos.codigo, nombre=datos.nombre, es_sistema=False, activo=True,
        por_areas=datos.por_areas, empresa_id=empresa_id,
    )
    sesion.add(rol)
    # Sin relationship, el flush no sabe que el rol va antes que sus permisos.
    sesion.flush()
    _reemplazar_permisos(sesion, rol, set(), permisos)
    sesion.flush()
    return rol_a_json(rol, sorted(permisos))


@rutas_de_roles.patch("/{rol_id}")
def editar_rol(
    empresa_id: uuid.UUID, rol_id: uuid.UUID, datos: CambiosDeRol, sesion: UsuariosEditar
) -> dict[str, Any]:
    """Solo uno propio: los del sistema no se editan (complemento de la 131, Jira MP-1)."""
    rol = _rol_propio(sesion, rol_id)
    actuales = set(permisos_por_rol(sesion, [rol.id]).get(rol.id, []))
    permisos = _ids_de_los_permisos(
        sesion, actuales if datos.permisos is None else set(datos.permisos)
    )
    _exigir_permisos_de_un_rol_propio(permisos.keys())
    cambia_por_areas = datos.por_areas is not None and datos.por_areas != rol.por_areas
    if cambia_por_areas:
        _exigir_sin_usuarios(sesion, rol)
    if ADMINISTRA in actuales - permisos.keys():
        _exigir_quien_administre(sesion, empresa_id, rol)
    rol.nombre = datos.nombre or rol.nombre
    rol.por_areas = rol.por_areas if datos.por_areas is None else datos.por_areas
    _reemplazar_permisos(sesion, rol, actuales, permisos)
    sesion.flush()
    return rol_a_json(rol, sorted(permisos))


def _rol_propio(sesion: Session, rol_id: uuid.UUID) -> Rol:
    """El de otra empresa no se encuentra, porque la RLS no lo deja ver (0011)."""
    rol = sesion.get(Rol, rol_id)
    if rol is None:
        raise ErrorDeLaApi(404, f"No existe el rol {rol_id} en esta empresa")
    if rol.empresa_id is None:
        raise ErrorDeLaApi(409, "Los roles del sistema no se editan")
    return rol


def _exigir_sin_usuarios(sesion: Session, rol: Rol) -> None:
    usuarios = sesion.scalar(
        select(func.count()).select_from(Acceso).where(Acceso.rol_id == rol.id)
    )
    if usuarios:
        raise ErrorDeLaApi(409, POR_AREAS_CON_USUARIOS[usuarios == 1].format(rol.nombre, usuarios))


def _exigir_quien_administre(sesion: Session, empresa_id: uuid.UUID, rol: Rol) -> None:
    """Los accesos de este rol pierden el permiso: tiene que administrar uno con otro rol
    (complemento de la 131, Jira MP-1, comentarios 10377 y 10383)."""
    if not queda_quien_administre(sesion, empresa_id, Acceso.rol_id != rol.id):
        raise ErrorDeLaApi(409, SIN_QUIEN_ADMINISTRE)


def _reemplazar_permisos(
    sesion: Session, rol: Rol, actuales: set[str], nuevos: dict[str, uuid.UUID]
) -> None:
    """Borra solo los que salen y agrega solo los que entran, como las áreas de un acceso."""
    salen = actuales - nuevos.keys()
    if salen:
        de_los_que_salen = select(Permiso.id).where(Permiso.codigo.in_(salen))
        sesion.execute(
            delete(RolPermiso).where(
                RolPermiso.rol_id == rol.id, RolPermiso.permiso_id.in_(de_los_que_salen)
            )
        )
    sesion.add_all(
        RolPermiso(id=uuid.uuid4(), rol_id=rol.id, permiso_id=nuevos[codigo])
        for codigo in nuevos.keys() - actuales
    )


def _exigir_codigo_libre(sesion: Session, codigo: str) -> None:
    """Entre los del sistema y los de la empresa de la ruta, que son los que deja ver la RLS
    (0011): el de otra empresa no choca."""
    es_del_sistema = sesion.scalar(select(Rol.empresa_id.is_(None)).where(Rol.codigo == codigo))
    if es_del_sistema is not None:
        raise ErrorDeLaApi(409, CODIGO_QUE_YA_EXISTE[es_del_sistema].format(codigo))


def _exigir_permisos_de_un_rol_propio(codigos: Iterable[str]) -> None:
    del_sistema = sorted(set(codigos) & SOLO_DEL_SISTEMA.keys())
    if del_sistema:
        codigo = del_sistema[0]
        raise ErrorDeLaApi(
            409, f"El permiso {codigo} es solo del rol {SOLO_DEL_SISTEMA[codigo]}: un rol propio"
            " no lo lleva"
        )


def _ids_de_los_permisos(sesion: Session, codigos: set[str]) -> dict[str, uuid.UUID]:
    consulta = select(Permiso.codigo, Permiso.id).where(Permiso.codigo.in_(codigos))
    ids = {codigo: permiso for codigo, permiso in sesion.execute(consulta)}
    que_no_existen = sorted(codigos - ids.keys())
    if que_no_existen:
        raise ErrorDeLaApi(422, f"No existe el permiso {que_no_existen[0]}")
    return ids


@rutas_de_permisos.get("")
def listar_permisos(sesion: UsuariosEditar) -> list[dict[str, Any]]:
    """Todos, por código, y cuáles lleva solo un rol del sistema. Son de todas las empresas,
    como los roles del sistema."""
    permisos = sesion.scalars(select(Permiso).order_by(Permiso.codigo)).all()
    return [
        {
            "codigo": permiso.codigo, "nombre": permiso.nombre,
            "es_solo_del_sistema": permiso.codigo in SOLO_DEL_SISTEMA,
        }
        for permiso in permisos
    ]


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
