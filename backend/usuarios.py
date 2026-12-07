"""Los usuarios de una empresa: quién entra, con qué rol y qué áreas ve (decisiones 30 y 52)."""

import uuid
from collections.abc import Sequence
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from backend.catalogos_por_archivo import areas_de
from backend.db.modelos import Acceso, AccesoArea, Rol, Usuario
from backend.errores import ErrorDeLaApi
from backend.permisos import requiere_permiso

UsuariosEditar = Annotated[Session, Depends(requiere_permiso("usuarios.editar"))]
# Si el rol es por áreas o no, lo que le falta o le sobra a la lista de áreas (decisión 131).
AREAS_QUE_NO_VAN = {
    True: "El rol {} es por áreas: elige al menos un área",
    False: "El rol {} ve todas las áreas: no lleva áreas",
}

rutas_de_usuarios = APIRouter(prefix="/empresas/{empresa_id}/usuarios")


class RolYAreas(BaseModel):
    """El rol en la empresa y, si es por áreas, las que ve."""

    rol_id: uuid.UUID
    areas: list[uuid.UUID] = []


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


@rutas_de_usuarios.patch("/{usuario_id}")
def cambiar_rol_y_areas(
    empresa_id: uuid.UUID, usuario_id: uuid.UUID, datos: RolYAreas, sesion: UsuariosEditar
) -> dict[str, Any]:
    """Cambia el acceso a la empresa; el usuario y su contraseña no se tocan."""
    acceso = sesion.scalar(
        select(Acceso).where(Acceso.empresa_id == empresa_id, Acceso.usuario_id == usuario_id)
    )
    if acceso is None:
        raise ErrorDeLaApi(404, f"No existe el usuario {usuario_id} en esta empresa")
    rol = validar_rol_y_areas(sesion, empresa_id, datos)
    acceso.rol_id = rol.id
    _reemplazar_areas(sesion, acceso, set(datos.areas))
    sesion.flush()
    email = sesion.get_one(Usuario, usuario_id).email
    return usuario_a_json(acceso, email, rol, datos.areas)


def validar_rol_y_areas(sesion: Session, empresa_id: uuid.UUID, datos: RolYAreas) -> Rol:
    """Un rol activo; con áreas solo si es por áreas, y todas de la empresa (131)."""
    rol = sesion.get(Rol, datos.rol_id)
    if rol is None or not rol.activo:
        raise ErrorDeLaApi(422, f"No existe el rol {datos.rol_id}")
    if rol.por_areas != bool(datos.areas):
        raise ErrorDeLaApi(422, AREAS_QUE_NO_VAN[rol.por_areas].format(rol.nombre))
    de_la_empresa = {area.id for area in areas_de(sesion, empresa_id)}
    ajenas = [area for area in datos.areas if area not in de_la_empresa]
    if ajenas:
        raise ErrorDeLaApi(422, f"El área {ajenas[0]} no es de esta empresa")
    return rol


def _reemplazar_areas(sesion: Session, acceso: Acceso, areas: set[uuid.UUID]) -> None:
    """Borra solo las que salen y agrega solo las que entran."""
    actuales = set(areas_por_acceso(sesion, [acceso.id]).get(acceso.id, []))
    if actuales - areas:
        sesion.execute(
            delete(AccesoArea).where(
                AccesoArea.acceso_id == acceso.id, AccesoArea.area_id.in_(actuales - areas)
            )
        )
    sesion.add_all(
        AccesoArea(id=uuid.uuid4(), acceso_id=acceso.id, empresa_id=acceso.empresa_id, area_id=area)
        for area in areas - actuales
    )
