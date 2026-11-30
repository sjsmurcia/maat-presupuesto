"""Los 12 meses del ejercicio: repartir el total del año y agruparlos en períodos."""

import enum
from collections.abc import Sequence
from decimal import Decimal

MESES = 12

# (mes_desde, mes_hasta), los dos incluidos: (1, 4) es de enero a abril.
Periodo = tuple[int, int]


class OpcionDePeriodo(enum.StrEnum):
    MENSUAL = "MENSUAL"
    BIMESTRAL = "BIMESTRAL"
    TRIMESTRAL = "TRIMESTRAL"
    CUATRIMESTRAL = "CUATRIMESTRAL"
    SEMESTRAL = "SEMESTRAL"
    ANUAL = "ANUAL"


def repartir_en_meses(total: Decimal) -> tuple[Decimal, ...]:
    """Reparte el total del año en 12 meses parejos, sin perder centavos (decisión 56).

    Los centavos que sobran van a los primeros meses.
    """
    raise NotImplementedError


def periodos_de(opcion: OpcionDePeriodo) -> tuple[Periodo, ...]:
    """Los rangos de meses de una opción rápida de la decisión 33."""
    raise NotImplementedError


def validar_periodos(periodos: Sequence[Periodo]) -> None:
    """Lanza ValueError si los períodos no agrupan bien los 12 meses (decisión 33)."""
    raise NotImplementedError
