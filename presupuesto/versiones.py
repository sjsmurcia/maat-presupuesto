"""Qué versión de una regla o de una base vale en un mes (decisiones 79, 84 y 124)."""

from collections.abc import Sequence
from typing import Protocol

from presupuesto.meses import MESES


class ConMesDesde(Protocol):
    @property
    def mes_desde(self) -> int: ...


def version_del_mes[V: ConMesDesde](versiones: Sequence[V], mes: int) -> V | None:
    """La versión que vale en `mes`: la de `mes_desde` más alto que no pase de `mes`.

    Recibe solo las vigentes; sin ninguna desde ese mes o antes devuelve None (12 y 82).
    """
    _validar_mes(mes)
    ya_empezaron = [version for version in versiones if version.mes_desde <= mes]
    return max(ya_empezaron, key=lambda version: version.mes_desde, default=None)


def versiones_por_aplicar[V: ConMesDesde](
    versiones: Sequence[V], ultimo_mes_cerrado: int
) -> tuple[V, ...]:
    """Las vigentes que todavía vale algún mes abierto, en el orden en que llegan (124).

    Una que solo vale en meses cerrados ya no se aplica: esos meses salen de su foto (21).
    """
    _validar_ultimo_mes_cerrado(ultimo_mes_cerrado)
    if ultimo_mes_cerrado == MESES:
        return ()
    primer_mes_abierto = ultimo_mes_cerrado + 1
    la_del_primer_mes = version_del_mes(versiones, primer_mes_abierto)
    desde = primer_mes_abierto if la_del_primer_mes is None else la_del_primer_mes.mes_desde
    return tuple(version for version in versiones if version.mes_desde >= desde)


def _validar_mes(mes: int) -> None:
    if not 1 <= mes <= MESES:
        raise ValueError(f"El mes {mes} tiene que estar entre 1 y {MESES}")


def _validar_ultimo_mes_cerrado(ultimo_mes_cerrado: int) -> None:
    if not 0 <= ultimo_mes_cerrado <= MESES:
        raise ValueError(
            f"El último mes cerrado {ultimo_mes_cerrado} tiene que estar entre 0 y {MESES}"
        )
