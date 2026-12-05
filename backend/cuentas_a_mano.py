"""Las cuentas a mano después del archivo: agregar y renombrar, sin borrar (decisiones 39 y 70)."""

import uuid
from typing import Annotated, Any

from fastapi import APIRouter
from pydantic import BaseModel, StringConstraints

from backend.cargas_del_real import cuentas_del_catalogo
from backend.catalogos_a_mano import Codigo, Nombre, NombreNuevo, exigir_sin_errores
from backend.catalogos_por_archivo import CatalogoEditar
from backend.cuentas import cuenta_a_json
from backend.db.modelos import Cuenta
from backend.errores import ErrorDeLaApi
from presupuesto.catalogos import FilaDeCuenta, buscar_errores_de_cuentas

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
    cuenta = sesion.get(Cuenta, (empresa_id, codigo))
    if cuenta is None:
        raise ErrorDeLaApi(404, f"No existe la cuenta {codigo}")
    cuenta.nombre = datos.nombre
    sesion.flush()
    return cuenta_a_json(cuenta)
