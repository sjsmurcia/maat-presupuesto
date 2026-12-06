"""Los 12 meses del ejercicio: repartir el total del año y agruparlos en períodos."""

import enum
from collections.abc import Sequence
from decimal import Decimal

from presupuesto.dominio import repartir_por_pesos

MESES = 12
NOMBRES_DE_LOS_MESES = (
    "enero", "febrero", "marzo", "abril", "mayo", "junio",
    "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre",
)

# (mes_desde, mes_hasta), los dos incluidos: (1, 4) es de enero a abril.
Periodo = tuple[int, int]


class OpcionDePeriodo(enum.StrEnum):
    MENSUAL = "MENSUAL"
    BIMESTRAL = "BIMESTRAL"
    TRIMESTRAL = "TRIMESTRAL"
    CUATRIMESTRAL = "CUATRIMESTRAL"
    SEMESTRAL = "SEMESTRAL"
    ANUAL = "ANUAL"


_MESES_POR_PERIODO: dict[OpcionDePeriodo, int] = {
    OpcionDePeriodo.MENSUAL: 1,
    OpcionDePeriodo.BIMESTRAL: 2,
    OpcionDePeriodo.TRIMESTRAL: 3,
    OpcionDePeriodo.CUATRIMESTRAL: 4,
    OpcionDePeriodo.SEMESTRAL: 6,
    OpcionDePeriodo.ANUAL: 12,
}


def repartir_en_meses(total: Decimal) -> tuple[Decimal, ...]:
    """Reparte el total del año en 12 meses parejos, sin perder centavos (decisión 56).

    Los centavos que sobran van a los primeros meses.
    """
    return repartir_por_pesos(total, [Decimal(1)] * MESES)


def periodos_de(opcion: OpcionDePeriodo) -> tuple[Periodo, ...]:
    """Los rangos de meses de una opción rápida de la decisión 33."""
    largo = _MESES_POR_PERIODO[opcion]
    return tuple((desde, desde + largo - 1) for desde in range(1, MESES + 1, largo))


def validar_periodos(periodos: Sequence[Periodo]) -> None:
    """Lanza ValueError si los períodos no agrupan bien los 12 meses (decisión 33)."""
    if not periodos:
        raise ValueError("Tiene que haber al menos un período")
    for desde, hasta in periodos:
        if not 1 <= desde <= hasta <= MESES:
            raise ValueError(
                f"El período de {desde} a {hasta} tiene que ir de un mes al mismo o a uno posterior, entre el mes 1 y el 12"
            )
    meses = [mes for desde, hasta in periodos for mes in range(desde, hasta + 1)]
    if len(meses) != len(set(meses)):
        raise ValueError("Los períodos se traslapan")
    if len(meses) != MESES:
        raise ValueError("Los períodos tienen que cubrir los 12 meses")


def validar_montos(montos: Sequence[Decimal]) -> None:
    """Lanza ValueError, con el nombre del mes, si un monto de la línea es negativo (127).

    El signo lo pone la naturaleza de la cuenta (decisión 64), no el monto.
    """
    for nombre, monto in zip(NOMBRES_DE_LOS_MESES, montos, strict=True):
        if monto < 0:
            raise ValueError(f"El monto de {nombre} no puede ser negativo")


def validar_total(total: Decimal) -> None:
    """Lanza ValueError si el total del año es negativo: la misma regla que un mes (127)."""
    if total < 0:
        raise ValueError("El total del año no puede ser negativo")
