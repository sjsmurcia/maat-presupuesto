"""Las empresas del usuario, con su rol, sus permisos y sus áreas (handoff, GET /empresas)."""

import uuid
from datetime import date
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from sqlalchemy import Row, select, text
from sqlalchemy.orm import Session

from backend.auth import SesionApi, UsuarioActual
from backend.db.modelos import Acceso, AccesoArea, Ejercicio, Empresa, Permiso, Rol, RolPermiso
from presupuesto.meses import MESES

rutas_de_empresas = APIRouter()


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
        filas = sesion.execute(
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
            .order_by(Empresa.nombre)
        ).all()
        return [
            {**_empresa_a_json(sesion, fila), **_ejercicio_actual(sesion, fila.id, hoy.year)}
            for fila in filas
        ]


def _ejercicio_actual(sesion: Session, empresa_id: uuid.UUID, anio: int) -> dict[str, Any]:
    """El ejercicio del año de hoy (decisión 61); si no existe, los tres datos van en null."""
    # La RLS de los ejercicios pide la empresa en la sesión, como en las rutas de una empresa.
    sesion.execute(text("SELECT set_config('app.empresa_id', :e, true)"), {"e": str(empresa_id)})
    ejercicio = sesion.scalar(
        select(Ejercicio).where(Ejercicio.empresa_id == empresa_id, Ejercicio.anio == anio)
    )
    if ejercicio is None:
        return {"ejercicio_actual": None, "mes_abierto": None, "estado_presupuesto": None}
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
