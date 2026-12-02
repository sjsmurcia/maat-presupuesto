"""Las filas del archivo del real: cuáles son movimientos, cuáles se ignoran y cuáles tienen error."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from datetime import date
from decimal import Decimal

from presupuesto.cuentas import Naturaleza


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
    raise NotImplementedError
