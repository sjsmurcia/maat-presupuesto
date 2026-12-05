"""Qué le toca a cada centro de un monto del mes, al cerrarlo (decisiones 12, 21, 45 y 97)."""

import enum
from dataclasses import dataclass
from decimal import Decimal

from presupuesto.clasificacion import Destino, TipoCeco
from presupuesto.distribucion import Asignacion, Regla


class Motivo(enum.StrEnum):
    """Por qué un genérico se quedó con su monto: el tablero lo avisa."""

    SIN_REGLA = "SIN_REGLA"  # decisión 12
    NO_ALCANZA_PARA_LOS_FIJOS = "NO_ALCANZA_PARA_LOS_FIJOS"  # decisiones 17 y 45


@dataclass(frozen=True)
class Reparto:
    destino: Destino
    asignaciones: tuple[Asignacion, ...]
    motivo: Motivo | None = None


def repartir_monto(
    centro: str, tipo: TipoCeco, monto: Decimal, regla: Regla | None
) -> Reparto:
    """Reparte lo real o lo presupuestado de un centro en un mes, con su regla si tiene.

    Si no alcanza para los fijos, queda en el genérico y se avisa: no traba el cierre.
    """
    raise NotImplementedError
