"""Las cuentas a mano después del archivo: agregar, renombrar e inactivar, sin borrar (39 y 70)."""

import uuid
from typing import Annotated, Any

from fastapi import APIRouter
from pydantic import BaseModel, StringConstraints
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.cargas_del_real import cuentas_del_catalogo
from backend.catalogos_a_mano import Codigo, Nombre, NombreNuevo, exigir_sin_errores
from backend.catalogos_por_archivo import CatalogoEditar
from backend.cuentas import cuenta_a_json
from backend.db.modelos import Cuenta
from backend.errores import ErrorDeLaApi
from backend.inactivacion import como_conflicto
from presupuesto.catalogos import FilaDeCuenta, buscar_errores_de_cuentas
from presupuesto.inactivacion import CuentaConSuperior, validar_inactivacion_de_la_cuenta

LaNaturaleza = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=12)]

rutas_de_las_cuentas_a_mano = APIRouter(prefix="/empresas/{empresa_id}/cuentas")
rutas = rutas_de_las_cuentas_a_mano


class CuentaNueva(BaseModel):
    codigo: Codigo
    nombre: Nombre
    codigo_superior: Codigo | None = None
    naturaleza: LaNaturaleza
    es_detalle: bool


@rutas.post("", status_code=201)
def agregar_cuenta(
    empresa_id: uuid.UUID, datos: CuentaNueva, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Pasa por las mismas reglas que una fila de la plantilla (decisión 122)."""
    fila = FilaDeCuenta(
        1, datos.codigo, datos.nombre, datos.codigo_superior, datos.naturaleza, datos.es_detalle
    )
    exigir_sin_errores(buscar_errores_de_cuentas([fila], cuentas_del_catalogo(sesion, empresa_id)))
    cuenta = Cuenta(
        empresa_id=empresa_id, codigo=datos.codigo, nombre=datos.nombre,
        codigo_superior=datos.codigo_superior, naturaleza=datos.naturaleza,
        es_detalle=datos.es_detalle, activa=True,
    )
    sesion.add(cuenta)
    sesion.flush()
    return cuenta_a_json(cuenta)


@rutas.patch("/{codigo}")
def renombrar_cuenta(
    empresa_id: uuid.UUID, codigo: str, datos: NombreNuevo, sesion: CatalogoEditar
) -> dict[str, Any]:
    """El código no cambia: con él lo amarran lo real y las líneas (decisión 70)."""
    cuenta = _buscar_cuenta(sesion, empresa_id, codigo)
    cuenta.nombre = datos.nombre
    sesion.flush()
    return cuenta_a_json(cuenta)


@rutas.post("/{codigo}/inactivar")
def inactivar_cuenta(
    empresa_id: uuid.UUID, codigo: str, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Sus líneas se quedan (58); las cuentas activas de debajo se inactivan antes (123)."""
    cuenta = _buscar_cuenta(sesion, empresa_id, codigo)
    with como_conflicto():
        validar_inactivacion_de_la_cuenta(codigo, _cuentas_con_superior(sesion, empresa_id))
    cuenta.activa = False
    sesion.flush()
    return cuenta_a_json(cuenta)


def _cuentas_con_superior(
    sesion: Session, empresa_id: uuid.UUID
) -> dict[str, CuentaConSuperior]:
    consulta = select(Cuenta).where(Cuenta.empresa_id == empresa_id)
    return {
        cuenta.codigo: CuentaConSuperior(cuenta.codigo_superior, cuenta.activa)
        for cuenta in sesion.scalars(consulta)
    }


def _buscar_cuenta(sesion: Session, empresa_id: uuid.UUID, codigo: str) -> Cuenta:
    cuenta = sesion.get(Cuenta, (empresa_id, codigo))
    if cuenta is None:
        raise ErrorDeLaApi(404, f"No existe la cuenta {codigo}")
    return cuenta
