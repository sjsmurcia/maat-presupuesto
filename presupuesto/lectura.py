"""La lectura de cada cuenta en el tablero: lo real contra lo presupuestado (decisiones 34, 47, 100 y 101)."""

import enum
from dataclasses import dataclass
from decimal import Decimal

from presupuesto.cuentas import Naturaleza


class Lectura(enum.StrEnum):
    """Una palabra por color: los ingresos tienen las suyas (decisión 101)."""

    SOBREGIRO = "SOBREGIRO"
    DENTRO = "DENTRO"
    SUBEJECUCION = "SUBEJECUCION"
    MAYOR_INGRESO = "MAYOR_INGRESO"
    MENOR_INGRESO = "MENOR_INGRESO"


# por naturaleza: la lectura sobre el umbral superior y la de abajo el inferior
_FUERA_DE_LOS_UMBRALES: dict[Naturaleza, tuple[Lectura, Lectura]] = {
    Naturaleza.GASTO: (Lectura.SOBREGIRO, Lectura.SUBEJECUCION),
    Naturaleza.COSTO: (Lectura.SOBREGIRO, Lectura.SUBEJECUCION),
    Naturaleza.INGRESO: (Lectura.MAYOR_INGRESO, Lectura.MENOR_INGRESO),
}


@dataclass(frozen=True)
class Umbrales:
    """Los de la empresa, en porcentaje de lo presupuestado; estos son los de inicio (decisión 47)."""

    superior: Decimal = Decimal(100)
    inferior: Decimal = Decimal(90)


def porcentaje_ejecutado(presupuesto: Decimal, real: Decimal) -> Decimal | None:
    """Lo real como porcentaje de lo presupuestado, sin redondear.

    None con presupuesto cero: no se divide entre cero (decisión 100).
    """
    if presupuesto == 0:
        return None
    return real * 100 / presupuesto


def leer_ejecucion(
    naturaleza: Naturaleza, presupuesto: Decimal, real: Decimal, umbrales: Umbrales
) -> Lectura:
    """La lectura de una cuenta: los umbrales son la orilla de dentro.

    Los ingresos se leen al revés, con sus propias palabras (decisiones 34 y 101).
    """
    if naturaleza not in _FUERA_DE_LOS_UMBRALES:
        raise ValueError(f"Una cuenta de {naturaleza} no se presupuesta")
    arriba, abajo = _FUERA_DE_LOS_UMBRALES[naturaleza]
    porcentaje = porcentaje_ejecutado(presupuesto, real)
    if porcentaje is None:
        return arriba if real > 0 else Lectura.DENTRO
    if porcentaje > umbrales.superior:
        return arriba
    if porcentaje < umbrales.inferior:
        return abajo
    return Lectura.DENTRO
