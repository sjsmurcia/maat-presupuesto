"""Las filas de las plantillas de los catálogos, revisadas contra lo que ya existe (39)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass

from presupuesto.real import ErrorDeFila


@dataclass(frozen=True)
class FilaDeArea:
    numero: int  # la fila del archivo, para que el error diga dónde está
    codigo: str
    nombre: str
    superior: str | None  # el código del área superior (decisiones 25 y 49)


@dataclass(frozen=True)
class FilaDeCentro:
    numero: int
    codigo: str
    nombre: str
    superior: str | None  # el código del centro superior (decisión 8)
    tipo: str
    area: str  # el código de su área (decisiones 26 y 49)


@dataclass(frozen=True)
class FilaDeCuenta:
    numero: int
    codigo: str
    nombre: str
    superior: str | None  # el código de su cuenta superior
    naturaleza: str
    es_detalle: bool


def buscar_errores_de_areas(
    filas: Sequence[FilaDeArea], existentes: Mapping[str, str]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas; `existentes` va del código al nombre.

    El superior puede estar en el archivo, antes o después de su sub-área, o ya existir.
    """
    raise NotImplementedError


def buscar_errores_de_centros(
    filas: Sequence[FilaDeCentro], existentes: frozenset[str], areas: frozenset[str]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra los códigos de centros y de áreas.

    La API decide qué áreas y qué centros pueden recibir uno nuevo: la regla no sabe de activos.
    """
    raise NotImplementedError


def buscar_errores_de_cuentas(
    filas: Sequence[FilaDeCuenta], existentes: frozenset[str]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra los códigos de cuentas que ya existen."""
    raise NotImplementedError
