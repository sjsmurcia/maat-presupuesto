"""Las filas del archivo del real: cuáles son movimientos, cuáles se ignoran y cuáles tienen error."""

from collections.abc import Callable, Mapping, Sequence
from dataclasses import dataclass
from datetime import date
from decimal import Decimal

from presupuesto.cuentas import Naturaleza
from presupuesto.dominio import CENTAVO

# cómo sale el monto del debe y el haber de la línea (decisión 64)
_SALDO_NATURAL: dict[Naturaleza, Callable[[Decimal, Decimal], Decimal]] = {
    Naturaleza.GASTO: lambda debe, haber: debe - haber,
    Naturaleza.COSTO: lambda debe, haber: debe - haber,
    Naturaleza.INGRESO: lambda debe, haber: haber - debe,
}

_DE_BALANCE = frozenset({Naturaleza.ACTIVO, Naturaleza.PASIVO, Naturaleza.PATRIMONIO})


@dataclass(frozen=True)
class FilaDelReal:
    numero: int  # la fila del archivo, para que el error diga dónde está
    fecha: date
    cuenta: str
    centro: str | None  # vacío en una contrapartida
    debe: Decimal
    haber: Decimal


@dataclass(frozen=True)
class CuentaDelCatalogo:
    naturaleza: Naturaleza
    es_detalle: bool
    esta_activa: bool


@dataclass(frozen=True)
class Movimiento:
    fila: int
    cuenta: str
    centro: str
    monto: Decimal


@dataclass(frozen=True)
class ErrorDeFila:
    fila: int
    mensaje: str


@dataclass(frozen=True)
class LecturaDelReal:
    movimientos: tuple[Movimiento, ...]
    ignoradas: int
    errores: tuple[ErrorDeFila, ...]


def leer_real(
    filas: Sequence[FilaDelReal],
    cuentas: Mapping[str, CuentaDelCatalogo],
    centros: frozenset[str],
    anio: int,
    mes: int,
) -> LecturaDelReal:
    """Clasifica cada fila del archivo de un mes (decisiones 62 a 65).

    Junta los errores de todas las filas en vez de parar en el primero: la vista previa
    los muestra todos, y que no entre nada si hay alguno (decisión 40) lo decide la API.
    """
    movimientos: list[Movimiento] = []
    errores: list[ErrorDeFila] = []
    ignoradas = 0
    for fila in filas:
        resultado = _leer_fila(fila, cuentas, centros, anio, mes)
        if isinstance(resultado, Movimiento):
            movimientos.append(resultado)
        elif isinstance(resultado, ErrorDeFila):
            errores.append(resultado)
        else:
            ignoradas += 1
    return LecturaDelReal(tuple(movimientos), ignoradas, tuple(errores))


def _leer_fila(
    fila: FilaDelReal,
    cuentas: Mapping[str, CuentaDelCatalogo],
    centros: frozenset[str],
    anio: int,
    mes: int,
) -> Movimiento | ErrorDeFila | None:
    """clasifica una fila None es una linea de balance que se ignora"""
    if (fila.fecha.year, fila.fecha.month) != (anio, mes):
        return ErrorDeFila(
            fila.numero,
            f"La fecha {fila.fecha} es de otro mes: el archivo es del mes {mes}/{anio}",
        )
    cuenta = cuentas.get(fila.cuenta)
    if cuenta is None:
        return ErrorDeFila(
            fila.numero, f"La cuenta {fila.cuenta} no está en el catálogo"
        )
    if cuenta.naturaleza in _DE_BALANCE:
        return None  # línea de balance, se ignora
    return _leer_linea_de_resultado(fila, cuenta, centros)


def _leer_linea_de_resultado(
    fila: FilaDelReal, cuenta: CuentaDelCatalogo, centros: frozenset[str]
) -> Movimiento | ErrorDeFila:
    """una linea de ingreso, costo o gasto: da su movimiento o su error"""
    if not cuenta.es_detalle:
        return ErrorDeFila(fila.numero, f"La cuenta {fila.cuenta} es de grupo")
    if not cuenta.esta_activa:
        return ErrorDeFila(fila.numero, f"La cuenta {fila.cuenta} está inactiva")
    if not fila.centro:
        return ErrorDeFila(
            fila.numero, f"La cuenta {fila.cuenta} lleva centro de costo o de beneficio"
        )
    if fila.centro not in centros:
        return ErrorDeFila(
            fila.numero, f"El centro {fila.centro} no existe o está inactivo"
        )
    error_de_montos = _buscar_error_de_montos(fila.debe, fila.haber)
    if error_de_montos is not None:
        return ErrorDeFila(fila.numero, error_de_montos)
    monto = _SALDO_NATURAL[cuenta.naturaleza](fila.debe, fila.haber)
    return Movimiento(fila.numero, fila.cuenta, fila.centro, monto)


def _buscar_error_de_montos(debe: Decimal, haber: Decimal) -> str | None:
    if debe < 0 or haber < 0:
        return "El debe y haber no pueden ser negativos"
    if any(monto != monto.quantize(CENTAVO) for monto in (debe, haber)):
        return "El debe y el haber no pueden tener más de 2 decimales"
    return None
