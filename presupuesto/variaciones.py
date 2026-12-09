"""Las mayores variaciones de un área en el mes, por cuenta (decisiones 106 y 136)."""

from collections.abc import Mapping
from decimal import Decimal

_CUANTAS = 5


def elegir_mayores_variaciones(variaciones: Mapping[str, Decimal]) -> list[str]:
    """Las cuentas que más se apartaron de lo presupuestado, de la mayor a la menor.

    Se mide en dinero y no en porcentaje: con poco presupuesto, el porcentaje se dispara.
    """
    con_variacion = [codigo for codigo, monto in variaciones.items() if monto != 0]
    ordenadas = sorted(
        con_variacion, key=lambda codigo: (-abs(variaciones[codigo]), codigo)
    )
    return ordenadas[:_CUANTAS]
