"""La carga del archivo del real de un mes: la vista previa y la carga (decisiones 37, 40 y 41)."""

import uuid
from dataclasses import dataclass
from datetime import UTC, datetime
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends, UploadFile
from fastapi.responses import JSONResponse
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from backend.archivo_del_real import ArchivoLeido, FilaDelArchivo, leer_archivo
from backend.auth import UsuarioActual
from backend.db.modelos import Carga, Centro, Cuenta, Ejercicio, MovimientoReal, Usuario
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import CERO, dinero_a_texto
from backend.permisos import requiere_permiso
from presupuesto.cuentas import Naturaleza
from presupuesto.meses import MESES
from presupuesto.real import CuentaDelCatalogo, ErrorDeFila, LecturaDelReal, Movimiento, leer_real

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


@rutas_del_real.post("", status_code=201, response_model=None)
def cargar_real(
    empresa_id: uuid.UUID, anio: int, archivo: UploadFile, usuario: UsuarioActual,
    sesion: RealCargar,
) -> dict[str, Any] | JSONResponse:
    """Entra entero o no entra (decisión 40); la carga vigente del mes queda reemplazada (41)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    mes = mes_abierto(ejercicio)
    real = leer_real_del_archivo(sesion, empresa_id, ejercicio, mes, archivo)
    if real.errores:
        return rechazo_del_archivo(real.errores)
    _reemplazar_la_vigente(sesion, ejercicio, mes)
    carga = Carga(
        empresa_id=empresa_id, ejercicio_id=ejercicio.id, mes=mes,
        archivo=(archivo.filename or "archivo")[:200], subido_por=usuario,
        ignoradas=real.lectura.ignoradas,
    )
    sesion.add(carga)
    sesion.flush()
    sesion.add_all(_movimientos(carga, real))
    sesion.flush()
    sesion.refresh(carga)  # la fecha de subida sale de la base
    email = sesion.scalar(select(Usuario.email).where(Usuario.id == usuario))
    return carga_a_json(carga, email, len(real.lectura.movimientos))


@rutas_del_real.get("")
def listar_cargas(empresa_id: uuid.UUID, anio: int, sesion: RealCargar) -> list[dict[str, Any]]:
    """Las cargas del ejercicio por mes, la más nueva primero: la vigente (decisión 41)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    consulta = (
        select(Carga, Usuario.email, func.count(MovimientoReal.id))
        .join(Usuario, Usuario.id == Carga.subido_por)
        .outerjoin(MovimientoReal, MovimientoReal.carga_id == Carga.id)
        .where(Carga.ejercicio_id == ejercicio.id)
        .group_by(Carga.id, Usuario.email)
        .order_by(Carga.mes, Carga.subido_en.desc())
    )
    return [carga_a_json(*fila) for fila in sesion.execute(consulta)]


def carga_a_json(carga: Carga, subido_por: str | None, movimientos: int) -> dict[str, Any]:
    reemplazada = carga.reemplazada_en
    return {
        "id": str(carga.id),
        "mes": carga.mes,
        "archivo": carga.archivo,
        "subido_por": subido_por,
        "subido_en": carga.subido_en.isoformat(),
        "ignoradas": carga.ignoradas,
        "movimientos": movimientos,
        "reemplazada_en": reemplazada.isoformat() if reemplazada is not None else None,
        "vigente": reemplazada is None,
    }


def rechazo_del_archivo(errores: tuple[ErrorDeFila, ...]) -> JSONResponse:
    filas = "fila" if len(errores) == 1 else "filas"
    mensaje = f"El archivo tiene {len(errores)} {filas} con error: no se cargó nada"
    return JSONResponse(
        status_code=422, content={"mensaje": mensaje, "errores": errores_a_json(errores)}
    )


def _reemplazar_la_vigente(sesion: Session, ejercicio: Ejercicio, mes: int) -> None:
    """La base deja una sola carga vigente por mes: la anterior se marca antes de crear la nueva."""
    vigente = sesion.scalar(
        select(Carga).where(
            Carga.ejercicio_id == ejercicio.id, Carga.mes == mes, Carga.reemplazada_en.is_(None)
        )
    )
    if vigente is not None:
        vigente.reemplazada_en = datetime.now(UTC)
        sesion.flush()


def _movimientos(carga: Carga, real: RealDelArchivo) -> list[MovimientoReal]:
    filas = {fila.real.numero: fila for fila in real.archivo.filas}
    return [
        _movimiento(carga, movimiento, filas[movimiento.fila])
        for movimiento in real.lectura.movimientos
    ]


def _movimiento(carga: Carga, movimiento: Movimiento, fila: FilaDelArchivo) -> MovimientoReal:
    """El debe y el haber como vinieron, y el monto con el signo del saldo natural (71)."""
    return MovimientoReal(
        empresa_id=carga.empresa_id, carga_id=carga.id, fila=movimiento.fila,
        comprobante=fila.comprobante, fecha=fila.real.fecha, descripcion=fila.descripcion,
        descripcion_linea=fila.descripcion_linea, cuenta=movimiento.cuenta,
        centro=movimiento.centro, debe=fila.real.debe, haber=fila.real.haber,
        monto=movimiento.monto,
    )


def leer_real_del_archivo(
    sesion: Session, empresa_id: uuid.UUID, ejercicio: Ejercicio, mes: int, archivo: UploadFile
) -> RealDelArchivo:
    """Lee las celdas y deja que el dominio clasifique cada fila con el catálogo de la empresa."""
    try:
        leido = leer_archivo(archivo.filename or "", contenido_del_archivo(archivo))
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error
    filas = [fila.real for fila in leido.filas]
    cuentas = cuentas_del_catalogo(sesion, empresa_id)
    lectura = leer_real(filas, cuentas, _centros(sesion, empresa_id), ejercicio.anio, mes)
    errores = sorted((*leido.errores, *lectura.errores), key=lambda error: error.fila)
    return RealDelArchivo(leido, lectura, tuple(errores))


def contenido_del_archivo(archivo: UploadFile) -> bytes:
    """Lee un byte más que el máximo: alcanza para saber que se pasa sin cargarlo entero."""
    contenido = archivo.file.read(PESO_MAXIMO + 1)
    if len(contenido) > PESO_MAXIMO:
        mensaje = "El archivo pesa más de 4 MB, que es lo máximo que se puede subir"
        raise ErrorDeLaApi(413, mensaje)
    return contenido


def errores_a_json(errores: tuple[ErrorDeFila, ...]) -> list[dict[str, Any]]:
    return [{"fila": error.fila, "mensaje": error.mensaje} for error in errores]


def cuentas_del_catalogo(sesion: Session, empresa_id: uuid.UUID) -> dict[str, CuentaDelCatalogo]:
    """Cada cuenta por su código, activa o no, para el dominio."""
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
