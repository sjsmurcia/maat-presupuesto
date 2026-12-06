"""Cuándo un área, un centro o una cuenta se puede inactivar (decisiones 123 y 124)."""

import pytest

from presupuesto.catalogos import AreaDelCatalogo, CentroDelCatalogo
from presupuesto.inactivacion import (
    CuentaConSuperior,
    LineaConGenerico,
    VersionDeRegla,
    validar_inactivacion_de_la_cuenta,
    validar_inactivacion_del_area,
    validar_inactivacion_del_centro,
)

AREAS = {
    "ADM": AreaDelCatalogo("Administración", None, esta_activa=True),
    "TI": AreaDelCatalogo("Tecnología", "ADM", esta_activa=True),
    "LEG": AreaDelCatalogo("Legal", "ADM", esta_activa=False),
    "COM": AreaDelCatalogo("Comercial", None, esta_activa=True),
    "MKT": AreaDelCatalogo("Mercadeo", "COM", esta_activa=False),
    "VTA": AreaDelCatalogo("Ventas", None, esta_activa=True),
    "CAJ": AreaDelCatalogo("Caja", "VTA", esta_activa=True),
    "SOP": AreaDelCatalogo("Soporte", None, esta_activa=True),
}
CENTROS = {
    "CC-1630": CentroDelCatalogo("CC-1600", "CAJ", esta_activo=True),  # en otra área (125)
    "CC-1610": CentroDelCatalogo("CC-1600", "TI", esta_activo=True),
    "CC-1600": CentroDelCatalogo(None, "TI", esta_activo=True),
    "CC-1620": CentroDelCatalogo("CC-1600", "TI", esta_activo=False),
    "CC-2000": CentroDelCatalogo(None, "COM", esta_activo=False),
    "CC-3000": CentroDelCatalogo(None, "VTA", esta_activo=True),
    "CC-3010": CentroDelCatalogo("CC-3000", "CAJ", esta_activo=True),
    "CC-4000": CentroDelCatalogo(None, "CAJ", esta_activo=True),
    "CC-4010": CentroDelCatalogo("CC-4000", "CAJ", esta_activo=False),
}

REGLAS = (
    VersionDeRegla(2026, "CC-1910", "5101", 1, frozenset({"CC-1600", "CC-1700"})),
    VersionDeRegla(2026, "CC-1920", "5205", 4, frozenset({"CC-1700"})),
    VersionDeRegla(
        2027, "CC-1940", "5206", 1, frozenset(),
        por_base={
            "Empleados": frozenset({"CC-1500", "CC-1510"}),
            "Metros": frozenset({"CC-1510"}),
        },
    ),
)
LINEAS = (
    LineaConGenerico(2026, "5101", "Licencias de oficina", "TI", "CC-1910"),
    LineaConGenerico(2027, "5205", "Limpieza", "ADM", "CC-1930"),
)


# Áreas


@pytest.mark.parametrize("codigo", ["COM", "SOP"], ids=["con-lo-inactivo", "sin-nada"])
def test_validar_inactivacion_del_area_sin_centros_ni_sub_areas_activos_no_lanza(
    codigo: str,
) -> None:
    assert validar_inactivacion_del_area(codigo, AREAS, CENTROS) is None


def test_validar_inactivacion_del_area_con_centros_activos_los_nombra_en_orden() -> None:
    # Act / Assert: un centro de un área inactiva no recibiría lo real (decisiones 74 y 123)
    with pytest.raises(ValueError, match="centros activos CC-1600, CC-1610$") as error:
        validar_inactivacion_del_area("TI", AREAS, CENTROS)
    assert "CC-1620" not in str(error.value)


def test_validar_inactivacion_del_area_con_sub_areas_activas_nombra_solo_las_de_abajo() -> None:
    # Act / Assert: los centros de TI los nombra TI, cuando se inactive
    with pytest.raises(ValueError, match="sub-áreas activas TI$") as error:
        validar_inactivacion_del_area("ADM", AREAS, CENTROS)
    assert "LEG" not in str(error.value)
    assert "CC-1600" not in str(error.value)


def test_validar_inactivacion_del_area_con_centros_y_sub_areas_activos_nombra_los_dos() -> None:
    # Act / Assert
    mensaje = "El área VTA todavía tiene los centros activos CC-3000 y las sub-áreas activas CAJ"
    with pytest.raises(ValueError, match=mensaje):
        validar_inactivacion_del_area("VTA", AREAS, CENTROS)


# Centros


@pytest.mark.parametrize("codigo", ["CC-1800", "CC-4000"], ids=["sin-nada", "con-lo-inactivo"])
def test_validar_inactivacion_del_centro_sin_sub_centros_activos_reglas_ni_lineas_no_lanza(
    codigo: str,
) -> None:
    assert validar_inactivacion_del_centro(codigo, CENTROS, REGLAS, LINEAS) is None


def test_validar_inactivacion_del_centro_con_sub_centros_activos_los_nombra() -> None:
    # Act / Assert: el árbol se cierra de abajo hacia arriba, como las áreas (decisión 123)
    mensaje = "El centro CC-3000 todavía tiene los sub-centros activos CC-3010$"
    with pytest.raises(ValueError, match=mensaje):
        validar_inactivacion_del_centro("CC-3000", CENTROS, REGLAS, LINEAS)


def test_validar_inactivacion_del_centro_con_sub_centros_y_una_regla_nombra_los_dos() -> None:
    # Act / Assert
    mensaje = (
        "El centro CC-1600 todavía tiene los sub-centros activos CC-1610, CC-1630 "
        "y sigue en la regla de CC-1910 en 5101 desde 1/2026$"
    )
    with pytest.raises(ValueError, match=mensaje):
        validar_inactivacion_del_centro("CC-1600", CENTROS, REGLAS, LINEAS)


@pytest.mark.parametrize(
    ("codigo", "nombradas"),
    [
        # recibe de dos reglas
        ("CC-1700", ["regla de CC-1910 en 5101 desde 1/2026",
                     "regla de CC-1920 en 5205 desde 4/2026"]),
        # es el genérico de una regla
        ("CC-1920", ["regla de CC-1920 en 5205 desde 4/2026"]),
        # es el genérico de una línea
        ("CC-1930", ["línea «Limpieza» de 5205 y ADM en 2027"]),
        # las dos cosas
        ("CC-1910", ["regla de CC-1910 en 5101 desde 1/2026",
                     "línea «Licencias de oficina» de 5101 y TI en 2026"]),
    ],
)
def test_validar_inactivacion_del_centro_en_una_regla_o_una_linea_las_nombra(
    codigo: str, nombradas: list[str]
) -> None:
    # Act / Assert: se corrigen antes con una versión nueva sin él (decisiones 86 y 124)
    with pytest.raises(ValueError, match=f"El centro {codigo} sigue en ") as error:
        validar_inactivacion_del_centro(codigo, CENTROS, REGLAS, LINEAS)
    assert [nombre for nombre in nombradas if nombre not in str(error.value)] == []
    assert str(error.value).count("regla de") + str(error.value).count("línea «") == len(nombradas)


def test_validar_inactivacion_del_centro_por_toda_la_base_nombra_la_regla_y_la_base() -> None:
    # Act / Assert: con toda la base recibe sin estar escrito en la regla (decisión 80)
    mensaje = (
        "El centro CC-1500 sigue en la regla de CC-1940 en 5206 desde 1/2027 "
        "por la base «Empleados»$"
    )
    with pytest.raises(ValueError, match=mensaje):
        validar_inactivacion_del_centro("CC-1500", CENTROS, REGLAS, LINEAS)


def test_validar_inactivacion_del_centro_en_dos_bases_de_una_regla_la_nombra_una_vez() -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="El centro CC-1510 sigue en la regla de CC-1940 ") as error:
        validar_inactivacion_del_centro("CC-1510", CENTROS, REGLAS, LINEAS)
    mensaje = str(error.value)
    assert (mensaje.count("regla de"), "«Empleados»" in mensaje, "«Metros»" in mensaje) == (
        1, True, True,
    )


# Cuentas

CUENTAS = {
    "5": CuentaConSuperior(None, esta_activa=True),
    "52": CuentaConSuperior("5", esta_activa=True),
    "5201": CuentaConSuperior("52", esta_activa=True),
    "51": CuentaConSuperior("5", esta_activa=True),
    "53": CuentaConSuperior("5", esta_activa=False),
    "6": CuentaConSuperior(None, esta_activa=True),
    "61": CuentaConSuperior("6", esta_activa=False),
}


@pytest.mark.parametrize(
    "codigo", ["5201", "6"], ids=["de-detalle", "con-lo-de-abajo-inactivo"]
)
def test_validar_inactivacion_de_la_cuenta_sin_cuentas_activas_debajo_no_lanza(
    codigo: str,
) -> None:
    assert validar_inactivacion_de_la_cuenta(codigo, CUENTAS) is None


def test_validar_inactivacion_de_la_cuenta_con_cuentas_activas_debajo_nombra_las_de_abajo() -> None:
    # Act / Assert: el árbol se cierra de abajo hacia arriba, como las áreas (decisión 123)
    mensaje = "La cuenta 5 todavía tiene debajo las cuentas activas 51, 52$"
    with pytest.raises(ValueError, match=mensaje):
        validar_inactivacion_de_la_cuenta("5", CUENTAS)
