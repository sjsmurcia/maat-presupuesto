"""Las cuentas por archivo, con plantilla, vista previa y todo o nada (decisiones 39, 40 y 122)."""

import uuid
from collections.abc import Sequence
from typing import Any

from fastapi import APIRouter, Response, UploadFile
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session

from backend.archivo_de_los_catalogos import COLUMNAS_DE_CUENTAS, leer_cuentas
from backend.cargas_del_real import cuentas_del_catalogo, errores_a_json, rechazo_del_archivo
from backend.catalogos_por_archivo import CatalogoEditar, descargar, juntar, leer_el_archivo
from backend.cuentas import cuenta_a_json
from backend.db.modelos import Cuenta
from presupuesto.catalogos import FilaDeCuenta, buscar_errores_de_cuentas
from presupuesto.real import ErrorDeFila

rutas_de_las_cuentas_por_archivo = APIRouter(prefix="/empresas/{empresa_id}/cuentas")
rutas = rutas_de_las_cuentas_por_archivo


@rutas.get("/plantilla")
def descargar_la_plantilla_de_cuentas(empresa_id: uuid.UUID, sesion: CatalogoEditar) -> Response:
    return descargar(COLUMNAS_DE_CUENTAS, "plantilla-cuentas.xlsx")


@rutas.post("/vista-previa")
def ver_vista_previa_de_cuentas(
    empresa_id: uuid.UUID, archivo: UploadFile, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Lo que entraría y todos los errores, sin guardar nada (decisión 40)."""
    filas, errores = _leer_las_cuentas(sesion, empresa_id, archivo)
    cuentas = [
        {"codigo": fila.codigo, "nombre": fila.nombre, "superior": fila.superior,
         "naturaleza": fila.naturaleza, "es_detalle": fila.es_detalle}
        for fila in filas
    ]
    return {"cuentas": cuentas, "errores": errores_a_json(errores)}


@rutas.post("/archivo", status_code=201, response_model=None)
def importar_cuentas(
    empresa_id: uuid.UUID, archivo: UploadFile, sesion: CatalogoEditar
) -> list[dict[str, Any]] | JSONResponse:
    """Entra entero o no entra (decisión 40), y no cambia ninguna de las que ya existen (119)."""
    filas, errores = _leer_las_cuentas(sesion, empresa_id, archivo)
    if errores:
        return rechazo_del_archivo(errores)
    nuevas = _guardar_cuentas(sesion, empresa_id, filas)
    return [cuenta_a_json(cuenta) for cuenta in sorted(nuevas, key=lambda cuenta: cuenta.codigo)]


def _leer_las_cuentas(
    sesion: Session, empresa_id: uuid.UUID, archivo: UploadFile
) -> tuple[tuple[FilaDeCuenta, ...], list[ErrorDeFila]]:
    filas, de_las_celdas = leer_el_archivo(archivo, leer_cuentas, "ninguna cuenta")
    existentes = cuentas_del_catalogo(sesion, empresa_id)
    return filas, juntar(de_las_celdas, buscar_errores_de_cuentas(filas, existentes))


def _guardar_cuentas(
    sesion: Session, empresa_id: uuid.UUID, filas: Sequence[FilaDeCuenta]
) -> list[Cuenta]:
    """Primero sin superior y después con él: así el orden de las filas no choca con la llave."""
    nuevas = [
        Cuenta(empresa_id=empresa_id, codigo=fila.codigo, nombre=fila.nombre,
               naturaleza=fila.naturaleza, es_detalle=fila.es_detalle, activa=True)
        for fila in filas
    ]
    sesion.add_all(nuevas)
    sesion.flush()
    for cuenta, fila in zip(nuevas, filas, strict=True):
        cuenta.codigo_superior = fila.superior
    sesion.flush()
    return nuevas
