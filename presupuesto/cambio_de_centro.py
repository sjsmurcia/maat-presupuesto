"""Un centro cambia de área, de superior o de tipo, pero no de código (decisiones 49 y 125)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass

from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo
from presupuesto.clasificacion import TipoCeco
from presupuesto.inactivacion import LineaConGenerico, VersionDeRegla


@dataclass(frozen=True)
class CambioDeCentro:
    superior: str | None  # el código de su centro superior, o None en una raíz
    area: str  # el código de su área


def validar_cambio_de_centro(
    codigo: str, cambio: CambioDeCentro, centros: Mapping[str, CentroDelCatalogo],
    areas: Mapping[str, AreaDelCatalogo],
) -> None:
    """Lanza ValueError si el área o el superior nuevos no pueden recibir el centro (120 y 125).

    Lo que no cambia no se revisa; el tipo lo revisa `validar_cambio_de_tipo`.
    """
    raise NotImplementedError


def validar_cambio_de_tipo(
    codigo: str, tipo: TipoCeco, reglas: Sequence[VersionDeRegla],
    lineas: Sequence[LineaConGenerico],
) -> None:
    """Lanza ValueError si con el tipo nuevo el centro deja mal una regla o una línea.

    El genérico de una regla o de una línea sigue genérico (12 y 29), y quien recibe de una
    regla, también por toda la base, no pasa a un tipo que no recibe (80 y 81).
    """
    raise NotImplementedError
