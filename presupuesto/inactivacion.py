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
    sub_centros = sorted(
        c for c, centro in centros.items() if centro.superior == codigo and centro.esta_activo
    )
    usos = [
        nombrar_regla(regla, codigo)
        for regla in reglas
        if regla.generico == codigo or recibe_de_la_regla(codigo, regla)
    ]
    usos += [nombrar_linea(linea) for linea in lineas if linea.generico == codigo]
    motivos = _juntar_motivos(
        ("todavía tiene los sub-centros activos", sub_centros, ", "), ("sigue en", usos, "; ")
    )
    if motivos:
        raise ValueError(f"El centro {codigo} {motivos}")


def validar_inactivacion_de_la_cuenta(
    codigo: str, cuentas: Mapping[str, CuentaConSuperior]
) -> None:
    """Lanza ValueError si la cuenta todavía tiene cuentas activas debajo, y las nombra.

    Sus líneas se quedan, como las de un área inactiva (58 y 123).
    """
    debajo = sorted(
        c for c, cuenta in cuentas.items() if cuenta.superior == codigo and cuenta.esta_activa
    )
    motivos = _juntar_motivos(("todavía tiene debajo las cuentas activas", debajo, ", "))
    if motivos:
        raise ValueError(f"La cuenta {codigo} {motivos}")


def _juntar_motivos(*motivos: tuple[str, Sequence[str], str]) -> str:
    """Los motivos que tienen algo, cada uno con lo suyo y su separador, unidos con «y»."""
    con_algo = [(que, separador.join(cosas)) for que, cosas, separador in motivos if cosas]
    return " y ".join(f"{que} {cosas}" for que, cosas in con_algo)


def recibe_de_la_regla(centro: str, regla: VersionDeRegla) -> bool:
    """Por un monto fijo, un pedazo, un destino o toda la base (80 y 86)."""
    por_base = any(centro in de_la_base for de_la_base in regla.por_base.values())
    return centro in regla.receptores or por_base


def nombrar_regla(regla: VersionDeRegla, centro: str) -> str:
    """La regla como la nombra un rechazo, con las bases por las que el centro recibe de ella."""
    nombre = f"la regla de {regla.generico} en {regla.cuenta} desde {regla.mes_desde}/{regla.anio}"
    bases = sorted(base for base, de_la_base in regla.por_base.items() if centro in de_la_base)
    if not bases:
        return nombre
    return f"{nombre} por la base {' y '.join(f'«{base}»' for base in bases)}"


def nombrar_linea(linea: LineaConGenerico) -> str:
    """La línea como la nombra un rechazo: su cuenta, su responsable y su año."""
    return (
        f"la línea «{linea.descripcion}» de {linea.cuenta} y {linea.responsable} "
        f"en {linea.anio}"
    )
