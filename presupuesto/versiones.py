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
    raise NotImplementedError


def _validar_mes(mes: int) -> None:
    if not 1 <= mes <= MESES:
        raise ValueError(f"El mes {mes} tiene que estar entre 1 y {MESES}")
