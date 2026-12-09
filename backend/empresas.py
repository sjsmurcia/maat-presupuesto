"""Las empresas del usuario, con su rol, sus permisos y sus áreas (handoff, GET /empresas), y
la que crea un administrador (decisión 135)."""

import uuid
from datetime import date
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import Row, Select, select, text
from sqlalchemy.orm import Session

from backend.auth import SesionApi, UsuarioActual
from backend.catalogos_a_mano import Nombre
from backend.db.modelos import Acceso, AccesoArea, Ejercicio, Empresa, Permiso, Rol, RolPermiso
from backend.errores import ErrorDeLaApi
from backend.permisos import tiene_permiso_en_alguna
from backend.usuarios import CREA_EMPRESAS
from presupuesto.meses import MESES

SIN_EMPRESAS_CREAR = f"Te falta el permiso {CREA_EMPRESAS}: solo un administrador crea empresas"
ROL_DE_QUIEN_LA_CREA = "administrador"  # un rol del sistema, sin empresa (migración 0013)
SIN_EJERCICIO = {"ejercicio_actual": None, "mes_abierto": None, "estado_presupuesto": None}

rutas_de_empresas = APIRouter()


class EmpresaNueva(BaseModel):
    """Solo el nombre: los umbrales arrancan en 100 y 90 (decisión 104)."""

    nombre: Nombre


def fecha_de_hoy() -> date:
    """El «hoy» de la API: una dependencia, para que los tests elijan la fecha."""
    return date.today()


Hoy = Annotated[date, Depends(fecha_de_hoy)]


@rutas_de_empresas.get("/empresas")
def listar_empresas(
    usuario: UsuarioActual, sesion: SesionApi, hoy: Hoy
) -> list[dict[str, Any]]:
    with sesion.begin():
        # La RLS deja ver solo las empresas de sus accesos activos (migración 0002).
        sesion.execute(text("SELECT set_config('app.usuario_id', :u, true)"), {"u": str(usuario)})
        filas = sesion.execute(_accesos_activos(usuario).order_by(Empresa.nombre)).all()
        return [
            {**_empresa_a_json(sesion, fila), **_ejercicio_actual(sesion, fila.id, hoy.year)}
            for fila in filas
        ]


@rutas_de_empresas.post("/empresas", status_code=201)
def crear_empresa(
    datos: EmpresaNueva, usuario: UsuarioActual, sesion: SesionApi
) -> dict[str, Any]:
    """Quien crea la empresa queda como su administrador, para configurarla y dar de alta a su
    gente; sin áreas, ve todas (decisiones 52 y 135)."""
    with sesion.begin():
        if not tiene_permiso_en_alguna(sesion, usuario, CREA_EMPRESAS):
            raise ErrorDeLaApi(403, SIN_EMPRESAS_CREAR)
        empresa_id = _insertar_empresa(sesion, datos.nombre)
        _dar_el_acceso_de_administrador(sesion, usuario, empresa_id)
        fila = sesion.execute(_accesos_activos(usuario).where(Empresa.id == empresa_id)).one()
        return {**_empresa_a_json(sesion, fila), **SIN_EJERCICIO}


def _insertar_empresa(sesion: Session, nombre: str) -> uuid.UUID:
    empresa_id = uuid.uuid4()
    # La RLS de las empresas solo deja escribir la de la sesión (migración 0001).
    sesion.execute(text("SELECT set_config('app.empresa_id', :e, true)"), {"e": str(empresa_id)})
    sesion.add(Empresa(id=empresa_id, nombre=nombre))
    sesion.flush()
    return empresa_id


def _dar_el_acceso_de_administrador(
    sesion: Session, usuario: uuid.UUID, empresa_id: uuid.UUID
) -> None:
    administrador = sesion.scalars(
        select(Rol.id).where(Rol.codigo == ROL_DE_QUIEN_LA_CREA, Rol.empresa_id.is_(None))
    ).one()
    sesion.add(
        Acceso(
            id=uuid.uuid4(), usuario_id=usuario, empresa_id=empresa_id, rol_id=administrador,
            activo=True,
        )
    )
    sesion.flush()


def _accesos_activos(usuario: uuid.UUID) -> Select[Any]:
    """Cada empresa del usuario con el rol de su acceso; lo demás lo agrega _empresa_a_json."""
    return (
        select(
            Acceso.id.label("acceso_id"),
            Empresa.id,
            Empresa.nombre,
            Rol.id.label("rol_id"),
            Rol.codigo.label("rol_codigo"),
            Rol.nombre.label("rol_nombre"),
        )
        .join(Empresa, Empresa.id == Acceso.empresa_id)
        .join(Rol, Rol.id == Acceso.rol_id)
        .where(Acceso.usuario_id == usuario, Acceso.activo)
    )


def _ejercicio_actual(sesion: Session, empresa_id: uuid.UUID, anio: int) -> dict[str, Any]:
    """El ejercicio del año de hoy (decisión 61); si no existe, los tres datos van en null."""
    # La RLS de los ejercicios pide la empresa en la sesión, como en las rutas de una empresa.
    sesion.execute(text("SELECT set_config('app.empresa_id', :e, true)"), {"e": str(empresa_id)})
    ejercicio = sesion.scalar(
        select(Ejercicio).where(Ejercicio.empresa_id == empresa_id, Ejercicio.anio == anio)
    )
    if ejercicio is None:
        return SIN_EJERCICIO
    cerrados = ejercicio.ultimo_mes_cerrado
    return {
        "ejercicio_actual": ejercicio.anio,
        "mes_abierto": cerrados + 1 if cerrados < MESES else None,
        "estado_presupuesto": ejercicio.estado,
    }


def _empresa_a_json(sesion: Session, fila: Row[Any]) -> dict[str, Any]:
    permisos = sesion.scalars(
        select(Permiso.codigo)
        .join(RolPermiso, RolPermiso.permiso_id == Permiso.id)
        .where(RolPermiso.rol_id == fila.rol_id)
        .order_by(Permiso.codigo)
    )
    areas = sesion.scalars(
        select(AccesoArea.area_id).where(AccesoArea.acceso_id == fila.acceso_id)
    )
    return {
        "id": str(fila.id),
        "nombre": fila.nombre,
        "rol": {"codigo": fila.rol_codigo, "nombre": fila.rol_nombre},
        "permisos": list(permisos),
        "areas": sorted(str(area) for area in areas) or None,  # sin áreas: ve todas
    }
