"""Las filas de las plantillas de los catálogos, revisadas contra lo que ya existe (39)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass

from presupuesto.real import CuentaDelCatalogo, ErrorDeFila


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


@dataclass(frozen=True)
class AreaDelCatalogo:
    nombre: str
    superior: str | None  # el código de su área superior
    esta_activa: bool


@dataclass(frozen=True)
class CentroDelCatalogo:
    superior: str | None  # el código de su centro superior
    area: str  # el código de su área
    esta_activo: bool


def buscar_errores_de_areas(
    filas: Sequence[FilaDeArea], existentes: Mapping[str, AreaDelCatalogo]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra las áreas que ya existen, por código.

    Un área inactiva sigue ocupando su código y su nombre, pero no recibe sub-áreas (120).
    """
    raise NotImplementedError


def buscar_errores_de_centros(
    filas: Sequence[FilaDeCentro],
    existentes: Mapping[str, CentroDelCatalogo],
    areas: Mapping[str, AreaDelCatalogo],
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra los centros y las áreas, por código.

    Un centro inactivo sigue ocupando su código; lo inactivo no recibe centros nuevos (120).
    """
    raise NotImplementedError


def buscar_errores_de_cuentas(
    filas: Sequence[FilaDeCuenta], existentes: Mapping[str, CuentaDelCatalogo]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra las cuentas que ya existen, por código.

    Su superior, del archivo o de las que ya existen, es de grupo, de su naturaleza (122) y
    activo: lo inactivo no recibe cuentas nuevas, aunque su código siga ocupado (120).
    """
    raise NotImplementedError
