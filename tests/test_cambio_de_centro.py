"""El cambio de área, de superior y de tipo de un centro (decisiones 8, 120 y 125)."""

import pytest

from presupuesto.cambio_de_centro import (
    CambioDeCentro,
    validar_cambio_de_centro,
    validar_cambio_de_tipo,
)
from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo
from presupuesto.clasificacion import TipoCeco
from presupuesto.inactivacion import LineaConGenerico, VersionDeRegla

AREAS = {
    "ADM": AreaDelCatalogo("Administración", None, esta_activa=True),
    "TI": AreaDelCatalogo("Tecnología", None, esta_activa=True),
    "MKT": AreaDelCatalogo("Mercadeo", None, esta_activa=False),
}
CENTROS = {
    "CC-1000": CentroDelCatalogo(None, "ADM", esta_activo=True),
    "CC-1600": CentroDelCatalogo("CC-1000", "TI", esta_activo=True),
    "CC-1610": CentroDelCatalogo("CC-1600", "TI", esta_activo=True),
    "CC-1620": CentroDelCatalogo("CC-1610", "TI", esta_activo=True),
    "CC-1950": CentroDelCatalogo(None, "MKT", esta_activo=False),
    # su superior y su área se inactivaron después; mientras no cambien, no se revisan
    "CC-1960": CentroDelCatalogo("CC-1950", "MKT", esta_activo=True),
}


@pytest.mark.parametrize(
    ("codigo", "cambio"),
    [
        ("CC-1960", CambioDeCentro("CC-1950", "MKT")),  # sin cambios: solo renombra o cambia el tipo
        ("CC-1610", CambioDeCentro("CC-1000", "ADM")),
        ("CC-1610", CambioDeCentro(None, "TI")),  # pasa a ser una raíz
        ("CC-1960", CambioDeCentro("CC-1950", "TI")),  # cambia solo de área
        ("CC-1960", CambioDeCentro("CC-1600", "MKT")),  # cambia solo de superior
    ],
)
def test_validar_cambio_de_centro_a_lo_activo_o_sin_cambiar_no_lanza(
    codigo: str, cambio: CambioDeCentro
) -> None:
    assert validar_cambio_de_centro(codigo, cambio, CENTROS, AREAS) is None


@pytest.mark.parametrize(
    ("area", "mensaje"), [("VTA", "El área VTA no existe"), ("MKT", "El área MKT está inactiva")]
)
def test_validar_cambio_de_centro_a_un_area_que_no_existe_o_esta_inactiva_lanza_error(
    area: str, mensaje: str
) -> None:
    # Act / Assert: lo inactivo no recibe nada nuevo (decisión 120)
    with pytest.raises(ValueError, match=mensaje):
        validar_cambio_de_centro("CC-1600", CambioDeCentro("CC-1000", area), CENTROS, AREAS)


@pytest.mark.parametrize(
    ("superior", "mensaje"),
    [
        ("CC-1699", "El centro superior CC-1699 no existe"),
        ("CC-1950", "El centro superior CC-1950 está inactivo"),
    ],
)
def test_validar_cambio_de_centro_bajo_un_superior_que_no_existe_o_esta_inactivo_lanza_error(
    superior: str, mensaje: str
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match=mensaje):
        validar_cambio_de_centro("CC-1600", CambioDeCentro(superior, "TI"), CENTROS, AREAS)


@pytest.mark.parametrize("superior", ["CC-1600", "CC-1610", "CC-1620"])
def test_validar_cambio_de_centro_bajo_si_mismo_o_uno_de_los_suyos_lanza_error(
    superior: str,
) -> None:
    # Act / Assert: el árbol de centros tiene que llegar a una raíz (decisión 8)
    with pytest.raises(ValueError, match="El centro CC-1600 formaría un ciclo con sus superiores"):
        validar_cambio_de_centro("CC-1600", CambioDeCentro(superior, "TI"), CENTROS, AREAS)


# Tipo

REGLAS = (
    VersionDeRegla(2026, "CC-1910", "5101", 1, frozenset({"CC-1600", "CC-1700"})),
    VersionDeRegla(2026, "CC-1920", "5205", 4, frozenset({"CC-1700"})),
    VersionDeRegla(2027, "CC-1940", "5206", 1, frozenset(), {"Empleados": frozenset({"CC-1500"})}),
)
LINEAS = (
    LineaConGenerico(2026, "5101", "Licencias de oficina", "TI", "CC-1910"),
    LineaConGenerico(2027, "5205", "Limpieza", "ADM", "CC-1930"),
)


@pytest.mark.parametrize(
    ("codigo", "tipo"),
    [
        ("CC-1800", TipoCeco.CEBE),  # no está en ninguna regla ni línea
        ("CC-1910", TipoCeco.GENERICO),  # el genérico sigue genérico
        ("CC-1930", TipoCeco.GENERICO),
        ("CC-1600", TipoCeco.INSTITUCIONAL),  # un receptor pasa a otro que recibe
        ("CC-1500", TipoCeco.ESPECIFICO),
    ],
)
def test_validar_cambio_de_tipo_que_no_deja_mal_una_regla_ni_una_linea_no_lanza(
    codigo: str, tipo: TipoCeco
) -> None:
    assert validar_cambio_de_tipo(codigo, tipo, REGLAS, LINEAS) is None


@pytest.mark.parametrize("tipo", [TipoCeco.ESPECIFICO, TipoCeco.INSTITUCIONAL, TipoCeco.CEBE])
def test_validar_cambio_de_tipo_del_generico_de_una_regla_y_una_linea_las_nombra(
    tipo: TipoCeco,
) -> None:
    # Act / Assert: sin genérico, su regla no reparte nada (decisiones 12 y 29)
    mensaje = (
        f"El centro CC-1910 no pasa a {tipo}: sigue en la regla de CC-1910 en 5101 desde 1/2026; "
        "la línea «Licencias de oficina» de 5101 y TI en 2026$"
    )
    with pytest.raises(ValueError, match=mensaje):
        validar_cambio_de_tipo("CC-1910", tipo, REGLAS, LINEAS)


def test_validar_cambio_de_tipo_del_generico_de_una_linea_la_nombra() -> None:
    # Act / Assert: la línea no sabría con qué regla partirse (decisión 29)
    mensaje = (
        "El centro CC-1930 no pasa a ESPECIFICO: "
        "sigue en la línea «Limpieza» de 5205 y ADM en 2027$"
    )
    with pytest.raises(ValueError, match=mensaje):
        validar_cambio_de_tipo("CC-1930", TipoCeco.ESPECIFICO, REGLAS, LINEAS)


@pytest.mark.parametrize("tipo", [TipoCeco.GENERICO, TipoCeco.CEBE])
def test_validar_cambio_de_tipo_de_un_receptor_a_uno_que_no_recibe_nombra_sus_reglas(
    tipo: TipoCeco,
) -> None:
    # Act / Assert: de una regla reciben los específicos y los institucionales (decisión 81)
    mensaje = (
        f"El centro CC-1700 no pasa a {tipo}: sigue en la regla de CC-1910 en 5101 desde 1/2026; "
        "la regla de CC-1920 en 5205 desde 4/2026$"
    )
    with pytest.raises(ValueError, match=mensaje):
        validar_cambio_de_tipo("CC-1700", tipo, REGLAS, LINEAS)


def test_validar_cambio_de_tipo_de_quien_recibe_por_toda_la_base_nombra_la_base() -> None:
    # Act / Assert: con toda la base recibe sin estar escrito en la regla (decisión 80)
    mensaje = (
        "El centro CC-1500 no pasa a GENERICO: sigue en la regla de CC-1940 en 5206 desde 1/2027 "
        "por la base «Empleados»$"
    )
    with pytest.raises(ValueError, match=mensaje):
        validar_cambio_de_tipo("CC-1500", TipoCeco.GENERICO, REGLAS, LINEAS)
