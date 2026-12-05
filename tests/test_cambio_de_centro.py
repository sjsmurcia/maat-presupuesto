"""El cambio de área y de superior de un centro (decisiones 8, 120 y 125)."""

import pytest

from presupuesto.cambio_de_centro import CambioDeCentro, validar_cambio_de_centro
from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo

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
