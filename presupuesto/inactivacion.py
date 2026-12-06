"""Cuándo un área, un centro o una cuenta se inactiva sin dejar a medias un cierre (123 y 124)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass, field

from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo


@dataclass(frozen=True)
class VersionDeRegla:
    anio: int
    generico: str
    cuenta: str
    mes_desde: int
    receptores: frozenset[str]  # los centros de sus montos fijos, de sus pedazos y sus destinos
    # los centros que reciben por «toda la base», con el nombre de esa base (80)
    por_base: Mapping[str, frozenset[str]] = field(default_factory=dict)


@dataclass(frozen=True)
class CuentaConSuperior:
    superior: str | None  # el código de su cuenta superior
    esta_activa: bool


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
    centros_activos = sorted(
        c for c, centro in centros.items() if centro.area == codigo and centro.esta_activo
    )
    sub_areas = sorted(
        a for a, area in areas.items() if area.superior == codigo and area.esta_activa
    )
    motivos = _juntar_motivos(
        ("los centros activos", centros_activos, ", "), ("las sub-áreas activas", sub_areas, ", ")
    )
    if motivos:
        raise ValueError(f"El área {codigo} todavía tiene {motivos}")


def validar_inactivacion_del_centro(
    codigo: str,
    centros: Mapping[str, CentroDelCatalogo],
    reglas: Sequence[VersionDeRegla],
    lineas: Sequence[LineaConGenerico],
) -> None:
    """Lanza ValueError si el centro tiene sub-centros activos o está en una regla o una línea.

    Recibe las versiones por aplicar y las líneas con algún mes abierto (124); quien recibe
    por toda la base está en la regla (80). El rechazo nombra lo que lo detiene.
    """
    raise NotImplementedError


def validar_inactivacion_de_la_cuenta(
    codigo: str, cuentas: Mapping[str, CuentaConSuperior]
) -> None:
    """Lanza ValueError si la cuenta todavía tiene cuentas activas debajo, y las nombra.

    Sus líneas se quedan, como las de un área inactiva (58 y 123).
    """
    raise NotImplementedError


def _juntar_motivos(*motivos: tuple[str, Sequence[str], str]) -> str:
    """Los motivos que tienen algo, cada uno con lo suyo y su separador, unidos con «y»."""
    con_algo = [(que, separador.join(cosas)) for que, cosas, separador in motivos if cosas]
    return " y ".join(f"{que} {cosas}" for que, cosas in con_algo)
