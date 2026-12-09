"""Los usuarios de una empresa: quién entra, con qué rol y qué áreas ve (decisiones 30 y 52)."""

import uuid
from collections.abc import Sequence
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pwdlib import PasswordHash
from pydantic import BaseModel, Field
from sqlalchemy import ColumnElement, delete, select
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.catalogos_por_archivo import areas_de
from backend.configuracion import hasher_de_la_api
from backend.db.modelos import Acceso, AccesoArea, Permiso, Rol, RolPermiso, Usuario
from backend.errores import ErrorDeLaApi
from backend.permisos import requiere_permiso, tiene_permiso
from backend.seguridad import LARGO_MINIMO_DE_LA_PASSWORD, hashear_password

ADMINISTRA = "usuarios.editar"
CREA_EMPRESAS = "empresas.crear"  # solo lo lleva el rol Administrador (decisión 135)
UsuariosEditar = Annotated[Session, Depends(requiere_permiso(ADMINISTRA))]
Hasher = Annotated[PasswordHash, Depends(hasher_de_la_api)]
INICIAL_CORTA = f"La contraseña inicial necesita {LARGO_MINIMO_DE_LA_PASSWORD} caracteres o más."
# El rol que crea empresas lo da, lo quita o lo inactiva solo quien también las crea (135).
SOLO_UN_ADMINISTRADOR = "Solo un administrador da el rol {}"
SOLO_UN_ADMINISTRADOR_LO_CAMBIA = (
    "Solo un administrador le cambia el rol o inactiva a quien tiene el rol {}"
)
ULTIMO_QUE_ADMINISTRA = (
    "Es el último que administra los usuarios de esta empresa: dale el permiso a otro antes"
)
# Si el acceso que ya tiene el correo está activo o no, por qué no se da de alta otra vez.
# El inactivo se reactiva, con su rol y sus áreas (complemento de la 131, Jira MP-1).
ACCESO_QUE_YA_EXISTE = {
    True: "{} ya tiene acceso a esta empresa",
    False: "{} tiene el acceso inactivo en esta empresa: reactívalo desde su fila",
}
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


class UsuarioNuevo(RolYAreas):
    """El correo, la contraseña inicial y su acceso a la empresa."""

    email: str = Field(min_length=3, max_length=320)
    password: str = Field(max_length=1024)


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


@rutas_de_usuarios.post("", status_code=201)
def dar_de_alta(
    empresa_id: uuid.UUID, datos: UsuarioNuevo, sesion: UsuariosEditar, hasher: Hasher,
    usuario_actual: UsuarioActual,
) -> dict[str, Any]:
    """Le da acceso a la empresa. Un correo que ya tiene cuenta sigue con su contraseña: la
    inicial no se usa, y el administrador de una empresa no le cambia la cuenta (131)."""
    if len(datos.password) < LARGO_MINIMO_DE_LA_PASSWORD:
        raise ErrorDeLaApi(422, INICIAL_CORTA)
    rol = validar_rol_y_areas(sesion, empresa_id, datos)
    exigir_quien_da_el_rol(sesion, empresa_id, usuario_actual, rol)
    email = datos.email.strip().lower()
    usuario = sesion.scalar(select(Usuario).where(Usuario.email == email))
    existente = _acceso_existente(sesion, empresa_id, usuario.id) if usuario else None
    if existente is not None:
        raise ErrorDeLaApi(409, ACCESO_QUE_YA_EXISTE[existente.activo].format(email))
    ya_tenia_cuenta = usuario is not None
    usuario = usuario or _crear_cuenta(sesion, hasher, email, datos.password)
    acceso = Acceso(
        id=uuid.uuid4(), usuario_id=usuario.id, empresa_id=empresa_id, rol_id=rol.id, activo=True
    )
    sesion.add(acceso)
    sesion.flush()
    _reemplazar_areas(sesion, acceso, set(datos.areas))
    sesion.flush()
    return {**usuario_a_json(acceso, email, rol, datos.areas), "ya_tenia_cuenta": ya_tenia_cuenta}


def _crear_cuenta(sesion: Session, hasher: PasswordHash, email: str, password: str) -> Usuario:
    usuario = Usuario(id=uuid.uuid4(), email=email, hash_password=hashear_password(hasher, password))
    sesion.add(usuario)
    # Sin relationship, el flush no sabe que la cuenta va antes que su acceso.
    sesion.flush()
    return usuario


@rutas_de_usuarios.patch("/{usuario_id}")
def cambiar_rol_y_areas(
    empresa_id: uuid.UUID, usuario_id: uuid.UUID, datos: RolYAreas, sesion: UsuariosEditar,
    usuario_actual: UsuarioActual,
) -> dict[str, Any]:
    """Cambia el acceso a la empresa; el usuario y su contraseña no se tocan."""
    acceso = _acceso_de(sesion, empresa_id, usuario_id)
    rol = validar_rol_y_areas(sesion, empresa_id, datos)
    exigir_quien_cambia_al_que_lo_tiene(sesion, empresa_id, usuario_actual, acceso)
    exigir_quien_da_el_rol(sesion, empresa_id, usuario_actual, rol)
    otros = Acceso.id != acceso.id
    rol_nuevo_administra = rol_tiene(sesion, rol.id, ADMINISTRA)
    if not rol_nuevo_administra and not queda_quien_administre(sesion, empresa_id, otros):
        raise ErrorDeLaApi(409, ULTIMO_QUE_ADMINISTRA)
    acceso.rol_id = rol.id
    _reemplazar_areas(sesion, acceso, set(datos.areas))
    sesion.flush()
    email = sesion.get_one(Usuario, usuario_id).email
    return usuario_a_json(acceso, email, rol, datos.areas)


@rutas_de_usuarios.post("/{usuario_id}/inactivar")
def inactivar(
    empresa_id: uuid.UUID, usuario_id: uuid.UUID, sesion: UsuariosEditar,
    usuario_actual: UsuarioActual,
) -> dict[str, Any]:
    """Ya no entra a esta empresa. Su rol y sus áreas se quedan en el acceso, y su cuenta
    también, porque puede entrar a otras."""
    acceso = _acceso_de(sesion, empresa_id, usuario_id)
    exigir_quien_cambia_al_que_lo_tiene(sesion, empresa_id, usuario_actual, acceso)
    if not queda_quien_administre(sesion, empresa_id, Acceso.id != acceso.id):
        raise ErrorDeLaApi(409, ULTIMO_QUE_ADMINISTRA)
    acceso.activo = False
    sesion.flush()
    return _acceso_a_json(sesion, acceso)


@rutas_de_usuarios.post("/{usuario_id}/reactivar")
def reactivar(
    empresa_id: uuid.UUID, usuario_id: uuid.UUID, sesion: UsuariosEditar,
    usuario_actual: UsuarioActual,
) -> dict[str, Any]:
    """Vuelve a entrar a esta empresa con el rol y las áreas que tenía, que se quedaron en el
    acceso (complemento de la 131, Jira MP-1). Volver con su rol es darle ese rol otra vez."""
    acceso = _acceso_de(sesion, empresa_id, usuario_id)
    exigir_quien_da_el_rol(sesion, empresa_id, usuario_actual, sesion.get_one(Rol, acceso.rol_id))
    acceso.activo = True
    sesion.flush()
    return _acceso_a_json(sesion, acceso)


def _acceso_a_json(sesion: Session, acceso: Acceso) -> dict[str, Any]:
    email = sesion.get_one(Usuario, acceso.usuario_id).email
    areas = areas_por_acceso(sesion, [acceso.id]).get(acceso.id, [])
    return usuario_a_json(acceso, email, sesion.get_one(Rol, acceso.rol_id), areas)


def _acceso_de(sesion: Session, empresa_id: uuid.UUID, usuario_id: uuid.UUID) -> Acceso:
    acceso = _acceso_existente(sesion, empresa_id, usuario_id)
    if acceso is None:
        raise ErrorDeLaApi(404, f"No existe el usuario {usuario_id} en esta empresa")
    return acceso


def _acceso_existente(
    sesion: Session, empresa_id: uuid.UUID, usuario_id: uuid.UUID
) -> Acceso | None:
    """Activo o no: un usuario tiene un solo acceso por empresa."""
    return sesion.scalar(
        select(Acceso).where(Acceso.empresa_id == empresa_id, Acceso.usuario_id == usuario_id)
    )


def rol_tiene(sesion: Session, rol_id: uuid.UUID, permiso: str) -> bool:
    """Si el rol lleva ese permiso."""
    consulta = (
        select(RolPermiso.id)
        .join(Permiso, Permiso.id == RolPermiso.permiso_id)
        .where(RolPermiso.rol_id == rol_id, Permiso.codigo == permiso)
    )
    return sesion.scalar(consulta) is not None


def exigir_quien_da_el_rol(
    sesion: Session, empresa_id: uuid.UUID, usuario_id: uuid.UUID, rol: Rol
) -> None:
    """El rol que crea empresas lo da solo quien las crea con su acceso a esta empresa: los
    roles viven en cada empresa (decisiones 30 y 135)."""
    _exigir_administrador(sesion, empresa_id, usuario_id, rol, SOLO_UN_ADMINISTRADOR)


def exigir_quien_cambia_al_que_lo_tiene(
    sesion: Session, empresa_id: uuid.UUID, usuario_id: uuid.UUID, acceso: Acceso
) -> None:
    """Y a quien lo tiene, solo otro administrador le cambia el rol o lo inactiva (135)."""
    rol = sesion.get_one(Rol, acceso.rol_id)
    _exigir_administrador(sesion, empresa_id, usuario_id, rol, SOLO_UN_ADMINISTRADOR_LO_CAMBIA)


def _exigir_administrador(
    sesion: Session, empresa_id: uuid.UUID, usuario_id: uuid.UUID, rol: Rol, mensaje: str
) -> None:
    if not rol_tiene(sesion, rol.id, CREA_EMPRESAS):
        return
    if not tiene_permiso(sesion, usuario_id, empresa_id, (CREA_EMPRESAS,)):
        raise ErrorDeLaApi(403, mensaje.format(rol.nombre))


def queda_quien_administre(
    sesion: Session, empresa_id: uuid.UUID, otros: ColumnElement[bool]
) -> bool:
    """Si uno de los [otros] accesos activos de la empresa administra los usuarios: la empresa
    no se queda sin nadie que los administre (complemento de la 131, Jira MP-1, 10377)."""
    consulta = (
        select(Acceso.id)
        .join(RolPermiso, RolPermiso.rol_id == Acceso.rol_id)
        .join(Permiso, Permiso.id == RolPermiso.permiso_id)
        .where(
            Acceso.empresa_id == empresa_id, Acceso.activo, otros, Permiso.codigo == ADMINISTRA
        )
        .limit(1)
    )
    return sesion.scalar(consulta) is not None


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
