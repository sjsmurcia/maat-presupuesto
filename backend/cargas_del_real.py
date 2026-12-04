"""La carga del archivo del real de un mes: la vista previa y la carga (decisiones 37, 40 y 41)."""

import uuid
from dataclasses import dataclass
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends, UploadFile
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.archivo_del_real import ArchivoLeido, leer_archivo
from backend.db.modelos import Centro, Cuenta, Ejercicio
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import CERO, dinero_a_texto
from backend.permisos import requiere_permiso
from presupuesto.cuentas import Naturaleza
from presupuesto.meses import MESES
from presupuesto.real import CuentaDelCatalogo, ErrorDeFila, LecturaDelReal, leer_real

RealCargar = Annotated[Session, Depends(requiere_permiso("real.cargar"))]
PESO_MAXIMO = 4 * 1024 * 1024  # 4 MB (decisión 77)

rutas_del_real = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/real")


@dataclass(frozen=True)
class RealDelArchivo:
    """El archivo leído y clasificado, con los errores de las dos partes juntos."""

    archivo: ArchivoLeido
    lectura: LecturaDelReal
    errores: tuple[ErrorDeFila, ...]

    @property
    def total(self) -> Decimal:
        return sum((movimiento.monto for movimiento in self.lectura.movimientos), CERO)


def mes_abierto(ejercicio: Ejercicio) -> int:
    """Los meses se cierran en orden (decisión 46); un mes cerrado no acepta archivos (41)."""
    if ejercicio.ultimo_mes_cerrado >= MESES:
        raise ErrorDeLaApi(
            409,
            f"El ejercicio {ejercicio.anio} tiene los 12 meses cerrados:"
            " ya no recibe archivos del real",
        )
    return ejercicio.ultimo_mes_cerrado + 1


@rutas_del_real.post("/vista-previa")
def ver_vista_previa(
    empresa_id: uuid.UUID, anio: int, archivo: UploadFile, sesion: RealCargar
) -> dict[str, Any]:
    """Muestra lo que entraría y todos los errores, sin guardar nada (decisión 40)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    mes = mes_abierto(ejercicio)
    real = leer_real_del_archivo(sesion, empresa_id, ejercicio, mes, archivo)
    return {
        "mes": mes,
        "movimientos": len(real.lectura.movimientos),
        "ignoradas": real.lectura.ignoradas,
        "errores": errores_a_json(real.errores),
        "total": dinero_a_texto(real.total),
    }


def leer_real_del_archivo(
    sesion: Session, empresa_id: uuid.UUID, ejercicio: Ejercicio, mes: int, archivo: UploadFile
) -> RealDelArchivo:
    """Lee las celdas y deja que el dominio clasifique cada fila con el catálogo de la empresa."""
    try:
        leido = leer_archivo(archivo.filename or "", _contenido(archivo))
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error
    filas = [fila.real for fila in leido.filas]
    lectura = leer_real(
        filas, _cuentas(sesion, empresa_id), _centros(sesion, empresa_id), ejercicio.anio, mes
    )
    errores = sorted((*leido.errores, *lectura.errores), key=lambda error: error.fila)
    return RealDelArchivo(leido, lectura, tuple(errores))


def _contenido(archivo: UploadFile) -> bytes:
    """Lee un byte más que el máximo: alcanza para saber que se pasa sin cargarlo entero."""
    contenido = archivo.file.read(PESO_MAXIMO + 1)
    if len(contenido) > PESO_MAXIMO:
        mensaje = "El archivo pesa más de 4 MB, que es lo máximo que se puede subir"
        raise ErrorDeLaApi(413, mensaje)
    return contenido


def errores_a_json(errores: tuple[ErrorDeFila, ...]) -> list[dict[str, Any]]:
    return [{"fila": error.fila, "mensaje": error.mensaje} for error in errores]


def _cuentas(sesion: Session, empresa_id: uuid.UUID) -> dict[str, CuentaDelCatalogo]:
    consulta = select(Cuenta).where(Cuenta.empresa_id == empresa_id)
    return {
        cuenta.codigo: CuentaDelCatalogo(
            Naturaleza(cuenta.naturaleza), cuenta.es_detalle, cuenta.activa
        )
        for cuenta in sesion.scalars(consulta)
    }


def _centros(sesion: Session, empresa_id: uuid.UUID) -> frozenset[str]:
    """Solo los activos: un centro inactivo no recibe lo real (decisión 74)."""
    consulta = select(Centro.codigo).where(Centro.empresa_id == empresa_id, Centro.activo)
    return frozenset(sesion.scalars(consulta))
