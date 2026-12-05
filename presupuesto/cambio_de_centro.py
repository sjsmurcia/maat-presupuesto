"""Un centro cambia de área, de superior o de tipo, pero no de código (decisiones 49 y 125)."""

from collections.abc import Mapping
from dataclasses import dataclass

from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo


@dataclass(frozen=True)
class CambioDeCentro:
    superior: str | None  # el código de su centro superior, o None en una raíz
    area: str  # el código de su área


def validar_cambio_de_centro(
    codigo: str, cambio: CambioDeCentro, centros: Mapping[str, CentroDelCatalogo],
    areas: Mapping[str, AreaDelCatalogo],
) -> None:
    """Lanza ValueError si el área o el superior nuevos no pueden recibir el centro (120 y 125).

    Lo que no cambia no se revisa; el tipo lo revisa `clasificar_movimiento` (decisión 12).
    """
    raise NotImplementedError
