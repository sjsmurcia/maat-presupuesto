"""Cuándo un área o un centro se inactiva sin dejar a medias un cierre (decisiones 123 y 124)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass

from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo


@dataclass(frozen=True)
class VersionDeRegla:
    anio: int
    generico: str
    cuenta: str
    mes_desde: int
    receptores: frozenset[str]  # los centros de sus montos fijos, de sus pedazos y sus destinos


@dataclass(frozen=True)
class LineaConGenerico:
    anio: int
    cuenta: str
    descripcion: str
    responsable: str  # el código de su área
    generico: str


def validar_inactivacion_del_area(
    codigo: str, areas: Mapping[str, AreaDelCatalogo], centros: Mapping[str, CentroDelCatalogo]
) -> None:
    """Lanza ValueError si el área todavía tiene centros o sub-áreas activos, y los nombra.

    Sus líneas no la detienen: se quedan, como las de una cuenta inactiva (58 y 123).
    """
    raise NotImplementedError


def validar_inactivacion_del_centro(
    codigo: str, reglas: Sequence[VersionDeRegla], lineas: Sequence[LineaConGenerico]
) -> None:
    """Lanza ValueError si el centro está en una regla o es el genérico de una línea, y las nombra.

    Recibe las versiones por aplicar y las líneas de los ejercicios con algún mes abierto (124).
    """
    raise NotImplementedError
