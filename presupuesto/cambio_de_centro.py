"""Un centro cambia de área, de superior o de tipo, pero no de código (decisiones 49 y 125)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass

from presupuesto.catalogos import (
    AreaDelCatalogo,
    CentroDelCatalogo,
    error_del_area,
    error_del_centro_superior,
    esta_en_un_ciclo,
)
from presupuesto.clasificacion import TipoCeco, recibe_de_una_regla
from presupuesto.inactivacion import (
    LineaConGenerico,
    VersionDeRegla,
    nombrar_linea,
    nombrar_regla,
    recibe_de_la_regla,
)


@dataclass(frozen=True)
class CambioDeCentro:
    superior: str | None  # el código de su centro superior, o None en una raíz
    area: str  # el código de su área


def validar_cambio_de_centro(
    codigo: str, cambio: CambioDeCentro, centros: Mapping[str, CentroDelCatalogo],
    areas: Mapping[str, AreaDelCatalogo],
) -> None:
    """Lanza ValueError si el área o el superior nuevos no pueden recibir el centro (120 y 125).

    Lo que no cambia no se revisa; el tipo lo revisa `validar_cambio_de_tipo`.
    """
    actual = centros[codigo]
    if cambio.superior is not None and cambio.superior != actual.superior:
        _validar_superior(codigo, cambio.superior, centros)
    if cambio.area != actual.area:
        _lanzar_si_hay(error_del_area(cambio.area, areas))


def validar_cambio_de_tipo(
    codigo: str, tipo: TipoCeco, reglas: Sequence[VersionDeRegla],
    lineas: Sequence[LineaConGenerico],
) -> None:
    """Lanza ValueError si con el tipo nuevo el centro deja mal una regla o una línea.

    El genérico de una regla o de una línea sigue genérico (12 y 29), y quien recibe de una
    regla, también por toda la base, no pasa a un tipo que no recibe (80 y 81).
    """
    sigue_siendo_generico = tipo == TipoCeco.GENERICO
    sigue_recibiendo = recibe_de_una_regla(tipo)
    usos = [
        nombrar_regla(regla, codigo)
        for regla in reglas
        if (regla.generico == codigo and not sigue_siendo_generico)
        or (recibe_de_la_regla(codigo, regla) and not sigue_recibiendo)
    ]
    if not sigue_siendo_generico:
        usos += [nombrar_linea(linea) for linea in lineas if linea.generico == codigo]
    if usos:
        raise ValueError(f"El centro {codigo} no pasa a {tipo}: sigue en {'; '.join(usos)}")


def _validar_superior(codigo: str, superior: str, centros: Mapping[str, CentroDelCatalogo]) -> None:
    _lanzar_si_hay(error_del_centro_superior(superior, centros))
    superiores = {c: centro.superior for c, centro in centros.items()} | {codigo: superior}
    if esta_en_un_ciclo(codigo, superiores):
        raise ValueError(f"El centro {codigo} formaría un ciclo con sus superiores")


def _lanzar_si_hay(error: str | None) -> None:
    if error is not None:
        raise ValueError(error)
