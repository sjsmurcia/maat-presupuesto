"""Tipos de centro: qué pasa con su movimiento real y quién recibe de una regla."""

import enum


class TipoCeco(enum.StrEnum):
    ESPECIFICO = "ESPECIFICO"  # un área concreta: Ventas, Bodega
    GENERICO = "GENERICO"  # gasto compartido que se reparte con una regla
    INSTITUCIONAL = "INSTITUCIONAL"  # por política no se distribuye
    CEBE = "CEBE"  # centro de beneficio: los ingresos se quedan donde cayeron


class Destino(enum.StrEnum):
    DIRECTO = "DIRECTO"  # se queda en el CeCo donde se cargó
    DISTRIBUIDO = "DISTRIBUIDO"  # se reparte con `distribuir`
    CENTRALIZADO = "CENTRALIZADO"  # queda en el CeCo, sin repartir


_DESTINOS: dict[tuple[TipoCeco, bool], Destino] = {
    (TipoCeco.ESPECIFICO, False): Destino.DIRECTO,
    (TipoCeco.GENERICO, True): Destino.DISTRIBUIDO,
    (TipoCeco.GENERICO, False): Destino.CENTRALIZADO,
    (TipoCeco.INSTITUCIONAL, False): Destino.CENTRALIZADO,
    (TipoCeco.CEBE, False): Destino.DIRECTO,
}
_RECIBEN_DE_UNA_REGLA = frozenset({TipoCeco.ESPECIFICO, TipoCeco.INSTITUCIONAL})


def clasificar_movimiento(tipo: TipoCeco, tiene_regla: bool) -> Destino:
    """Decide si el gasto va directo, se distribuye o queda centralizado.

    Un genérico sin regla queda centralizado para que un CeCo nuevo no trabe
    el cierre; el tablero avisa que quedó dinero sin distribuir.
    """
    destino = _DESTINOS.get((tipo, tiene_regla))
    if destino is None:
        raise ValueError(f"Un CeCo {tipo} no puede tener regla de distribucion")
    return destino


def recibe_de_una_regla(tipo: TipoCeco) -> bool:
    """Dice si un centro recibe de una regla de distribución (decisiones 81 y 91).

    Un genérico no recibe, para que el cierre reparta en una sola pasada.
    """
    return tipo in _RECIBEN_DE_UNA_REGLA
