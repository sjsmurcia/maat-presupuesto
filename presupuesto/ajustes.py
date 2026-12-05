"""Los ajustes del presupuesto aprobado: traslados, aumentos y rebajas (32 y 111 a 118)."""

import enum
from collections.abc import Mapping, Sequence
from dataclasses import dataclass, replace
from decimal import Decimal

from presupuesto.cuentas import Naturaleza

LineaYMes = tuple[str, int]  # una línea de detalle en un mes del ejercicio


class TipoDeAjuste(enum.StrEnum):
    TRASLADO = (
        "TRASLADO"  # mueve entre líneas o meses sin cambiar el total (decisión 111)
    )
    AUMENTO = "AUMENTO"
    REBAJA = "REBAJA"


class EstadoDelAjuste(enum.StrEnum):
    """Solo el aprobado cambia el vigente (decisión 116)."""

    PENDIENTE = "PENDIENTE"
    APROBADO = "APROBADO"
    RECHAZADO = "RECHAZADO"


@dataclass(frozen=True)
class MovimientoDeAjuste:
    linea: str
    mes: int
    monto: Decimal  # positivo sube y negativo baja


@dataclass(frozen=True)
class Ajuste:
    """Un documento con uno o más movimientos, que se aprueba completo (decisión 117)."""

    tipo: TipoDeAjuste
    movimientos: tuple[MovimientoDeAjuste, ...]
    estado: EstadoDelAjuste = EstadoDelAjuste.PENDIENTE


def validar_ajuste(
    ajuste: Ajuste,
    naturalezas: Mapping[str, Naturaleza],
    vigente: Mapping[LineaYMes, Decimal],
    ultimo_mes_cerrado: int,
    inactivas: Mapping[str, str],
) -> None:
    """Lanza ValueError si el ajuste no se puede registrar ni aprobar (58, 111, 112 y 117).

    `inactivas` nombra lo inactivo de cada línea que ya no recibe, como «el área VEN» (120).
    Al aprobar se vuelve a llamar con el vigente de ese día: otro ajuste pudo cambiarlo (116).
    """
    raise NotImplementedError


def validar_cuatro_ojos(registrado_por: str, usuario: str) -> None:
    """Lanza ValueError si quien aprueba o rechaza es quien registró el ajuste (decisión 116)."""
    if usuario == registrado_por:
        raise ValueError("Quien registró el ajuste no lo puede aprobar ni rechazar")


_TIPO_AL_REVES: dict[TipoDeAjuste, TipoDeAjuste] = {
    TipoDeAjuste.TRASLADO: TipoDeAjuste.TRASLADO,
    TipoDeAjuste.AUMENTO: TipoDeAjuste.REBAJA,
    TipoDeAjuste.REBAJA: TipoDeAjuste.AUMENTO,
}


def ajuste_al_reves(ajuste: Ajuste) -> Ajuste:
    """El ajuste que anula a uno aprobado; pasa por la misma aprobación (decisiones 115 y 116)."""
    if ajuste.estado != EstadoDelAjuste.APROBADO:
        raise ValueError("Solo se anula un ajuste aprobado")
    movimientos = tuple(
        replace(movimiento, monto=-movimiento.monto)
        for movimiento in ajuste.movimientos
    )
    return Ajuste(_TIPO_AL_REVES[ajuste.tipo], movimientos)


def calcular_vigente(
    original: Mapping[LineaYMes, Decimal], ajustes: Sequence[Ajuste]
) -> dict[LineaYMes, Decimal]:
    """El original más los movimientos de los ajustes aprobados, por línea y mes (116 y 118).

    Una línea creada por un ajuste no tiene original: parte de cero (decisión 114).
    """
    vigente = dict(original)
    for ajuste in ajustes:
        if ajuste.estado != EstadoDelAjuste.APROBADO:
            continue
        for movimiento in ajuste.movimientos:
            clave = (movimiento.linea, movimiento.mes)
            vigente[clave] = vigente.get(clave, Decimal("0.00")) + movimiento.monto
    return vigente
