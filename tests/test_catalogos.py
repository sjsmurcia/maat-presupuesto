"""Las filas de las plantillas de áreas y de centros (decisiones 8, 9, 10, 25, 26, 39, 49 y 120)."""

import pytest

from presupuesto.catalogos import (
    AreaDelCatalogo,
    CentroDelCatalogo,
    FilaDeArea,
    FilaDeCentro,
    buscar_errores_de_areas,
    buscar_errores_de_centros,
)
from presupuesto.real import ErrorDeFila

AREAS_EXISTENTES = {
    "ADM": AreaDelCatalogo("Administración", None, esta_activa=True),
    "COM": AreaDelCatalogo("Comercial", None, esta_activa=True),
    "MKT": AreaDelCatalogo("Mercadeo", "COM", esta_activa=False),
}
CENTROS_EXISTENTES = {
    "CC-1000": CentroDelCatalogo(None, "ADM", esta_activo=True),
    "CC-1910": CentroDelCatalogo("CC-1000", "ADM", esta_activo=True),
    "CC-1950": CentroDelCatalogo(None, "MKT", esta_activo=False),
}
AREAS = {
    "ADM": AreaDelCatalogo("Administración", None, esta_activa=True),
    "TI": AreaDelCatalogo("Tecnología", None, esta_activa=True),
    "MKT": AreaDelCatalogo("Mercadeo", None, esta_activa=False),
}


def _area(numero: int, codigo: str, superior: str | None = None, nombre: str = "") -> FilaDeArea:
    return FilaDeArea(numero, codigo, nombre or f"Área {codigo}", superior)


def _centro(
    numero: int, codigo: str, superior: str | None = None, tipo: str = "ESPECIFICO",
    area: str = "TI",
) -> FilaDeCentro:
    return FilaDeCentro(numero, codigo, f"Centro {codigo}", superior, tipo, area)


def _areas(*filas: FilaDeArea) -> tuple[ErrorDeFila, ...]:
    return buscar_errores_de_areas(list(filas), AREAS_EXISTENTES)


def _centros(*filas: FilaDeCentro) -> tuple[ErrorDeFila, ...]:
    return buscar_errores_de_centros(list(filas), CENTROS_EXISTENTES, AREAS)


def _unico_error(errores: tuple[ErrorDeFila, ...]) -> tuple[int, str]:
    assert len(errores) == 1
    return errores[0].fila, errores[0].mensaje


# Áreas


def test_buscar_errores_de_areas_sin_problemas_no_da_ninguno() -> None:
    # Act: TI y Ventas en la raíz o bajo una que ya existe, y Soporte bajo una del archivo
    errores = _areas(
        _area(2, "TI"), _area(3, "VTA", superior="COM"), _area(4, "SOP", superior="TI"),
    )
    # Assert
    assert errores == ()


def test_buscar_errores_de_areas_con_el_superior_mas_abajo_en_el_archivo_no_da_ninguno() -> None:
    # Act: el orden de las filas no importa
    errores = _areas(_area(2, "SOP", superior="TI"), _area(3, "TI"))
    # Assert
    assert errores == ()


def test_buscar_errores_de_areas_sin_filas_no_da_ninguno() -> None:
    assert _areas() == ()


def test_buscar_errores_de_areas_un_codigo_repetido_en_el_archivo_es_error_de_la_segunda() -> None:
    # Act
    errores = _areas(_area(2, "TI", nombre="Tecnología"), _area(3, "TI", nombre="Sistemas"))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 3
    assert "TI está repetida" in mensaje


@pytest.mark.parametrize("codigo", ["ADM", "MKT"], ids=["activa", "inactiva"])
def test_buscar_errores_de_areas_un_codigo_que_ya_existe_es_error(codigo: str) -> None:
    # Act: el código no cambia ni se libera (decisión 49)
    errores = _areas(_area(2, codigo, nombre="Otra área"))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert f"{codigo} ya existe" in mensaje


@pytest.mark.parametrize(
    ("filas", "subcadena"),
    [
        ([_area(2, "TI", nombre="Tecnología"), _area(3, "SIS", nombre="Tecnología")],
         "«Tecnología» está repetido"),
        ([_area(2, "TI"), _area(3, "GER", nombre="Administración")],
         "«Administración» ya es de otra área"),
        ([_area(2, "TI"), _area(3, "PUB", nombre="Mercadeo")], "«Mercadeo» ya es de otra área"),
    ],
)
def test_buscar_errores_de_areas_un_nombre_repetido_es_error(
    filas: list[FilaDeArea], subcadena: str
) -> None:
    # Act
    errores = _areas(*filas)
    # Assert: dos áreas con el mismo nombre no se distinguen en la pantalla
    fila, mensaje = _unico_error(errores)
    assert fila == 3
    assert subcadena in mensaje


def test_buscar_errores_de_areas_un_area_superior_que_no_existe_es_error() -> None:
    # Act
    errores = _areas(_area(2, "TI"), _area(3, "SOP", superior="SIS"))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 3
    assert "superior SIS no existe" in mensaje


@pytest.mark.parametrize(
    "filas",
    [
        [_area(2, "PUB", superior="MKT")],
        # la fila 2 no la reactiva: ya existe
        [_area(2, "MKT"), _area(3, "PUB", superior="MKT")],
    ],
)
def test_buscar_errores_de_areas_bajo_un_area_superior_inactiva_es_error(
    filas: list[FilaDeArea],
) -> None:
    # Act
    errores = _areas(*filas)
    # Assert: lo inactivo no recibe nada nuevo (decisión 120)
    assert len(errores) == len(filas)
    assert errores[-1].fila == filas[-1].numero
    assert "superior MKT está inactiva" in errores[-1].mensaje


@pytest.mark.parametrize(
    ("filas", "en_el_ciclo"),
    [
        ([_area(2, "TI", superior="TI")], [2]),
        ([_area(2, "TI", superior="SOP"), _area(3, "SOP", superior="TI")], [2, 3]),
        (
            [_area(2, "A", superior="B"), _area(3, "B", superior="C"), _area(4, "C", superior="A")],
            [2, 3, 4],
        ),
        # D cuelga del ciclo pero no está en él: su superior sí existe
        ([_area(2, "D", superior="A"), _area(3, "A", superior="B"), _area(4, "B", superior="A")],
         [3, 4]),
    ],
)
def test_buscar_errores_de_areas_un_ciclo_de_superiores_es_error_de_cada_area_del_ciclo(
    filas: list[FilaDeArea], en_el_ciclo: list[int]
) -> None:
    # Act
    errores = _areas(*filas)
    # Assert: el árbol tiene que llegar a una raíz (decisión 25)
    assert [error.fila for error in errores] == en_el_ciclo
    assert all("ciclo" in error.mensaje for error in errores)


def test_buscar_errores_de_areas_da_uno_por_fila_en_el_orden_del_archivo() -> None:
    # Act: la fila 2 ya existe, su nombre es de otra área y su superior no existe
    errores = _areas(
        _area(2, "ADM", superior="XYZ", nombre="Comercial"), _area(3, "TI"),
        _area(4, "SOP", superior="SOP"), _area(5, "RED", superior="NADA"),
    )
    # Assert: el de la fila 2 es el del código
    assert [error.fila for error in errores] == [2, 4, 5]
    assert "ADM ya existe" in errores[0].mensaje


# Centros


def test_buscar_errores_de_centros_sin_problemas_no_da_ninguno() -> None:
    # Act: uno de cada tipo, en la raíz, bajo uno que ya existe y bajo uno del archivo
    errores = _centros(
        _centro(2, "CC-1600"),
        _centro(3, "CC-1920", superior="CC-1600", tipo="GENERICO"),
        _centro(4, "CC-1990", superior="CC-1000", tipo="INSTITUCIONAL", area="ADM"),
        _centro(5, "CB-0100", tipo="CEBE"),
    )
    # Assert
    assert errores == ()


def test_buscar_errores_de_centros_con_el_superior_mas_abajo_en_el_archivo_no_da_ninguno() -> None:
    # Act
    errores = _centros(_centro(2, "CC-1610", superior="CC-1600"), _centro(3, "CC-1600"))
    # Assert
    assert errores == ()


@pytest.mark.parametrize("tipo", ["COSTO", "especifico", "ESPECÍFICO", "CECO"])
def test_buscar_errores_de_centros_un_tipo_que_no_existe_es_error(tipo: str) -> None:
    # Act
    errores = _centros(_centro(2, "CC-1600", tipo=tipo))
    # Assert: los tipos son los de la decisión 10, como los guarda la base
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert f"tipo «{tipo}» no existe" in mensaje


@pytest.mark.parametrize(
    ("area", "subcadena"), [("VTA", "área VTA no existe"), ("MKT", "área MKT está inactiva")]
)
def test_buscar_errores_de_centros_un_area_que_no_existe_o_esta_inactiva_es_error(
    area: str, subcadena: str
) -> None:
    # Act: cada centro pertenece a exactamente un área (decisión 26), y una inactiva no recibe (120)
    errores = _centros(_centro(2, "CC-1600", area=area))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert subcadena in mensaje


@pytest.mark.parametrize(
    ("filas", "subcadena"),
    [
        ([_centro(2, "CC-1600"), _centro(3, "CC-1600", area="ADM")], "CC-1600 está repetido"),
        ([_centro(2, "CC-1600"), _centro(3, "CC-1910", tipo="GENERICO")], "CC-1910 ya existe"),
        ([_centro(2, "CC-1600"), _centro(3, "CC-1950")], "CC-1950 ya existe"),
    ],
)
def test_buscar_errores_de_centros_un_codigo_repetido_es_error(
    filas: list[FilaDeCentro], subcadena: str
) -> None:
    # Act
    errores = _centros(*filas)
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 3
    assert subcadena in mensaje


@pytest.mark.parametrize(
    ("superior", "subcadena"),
    [("CC-1699", "superior CC-1699 no existe"), ("CC-1950", "superior CC-1950 está inactivo")],
)
def test_buscar_errores_de_centros_un_centro_superior_que_no_existe_o_esta_inactivo_es_error(
    superior: str, subcadena: str
) -> None:
    # Act: lo inactivo no recibe nada nuevo (decisión 120)
    errores = _centros(_centro(2, "CC-1610", superior=superior))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert subcadena in mensaje


@pytest.mark.parametrize(
    ("filas", "en_el_ciclo"),
    [
        ([_centro(2, "CC-1600", superior="CC-1600")], [2]),
        ([_centro(2, "CC-1600", superior="CC-1610"), _centro(3, "CC-1610", superior="CC-1600")],
         [2, 3]),
        ([_centro(2, "CC-1620", superior="CC-1600"), _centro(3, "CC-1600", superior="CC-1610"),
          _centro(4, "CC-1610", superior="CC-1600")], [3, 4]),
    ],
)
def test_buscar_errores_de_centros_un_ciclo_de_superiores_es_error_de_cada_centro_del_ciclo(
    filas: list[FilaDeCentro], en_el_ciclo: list[int]
) -> None:
    # Act
    errores = _centros(*filas)
    # Assert: el árbol de centros tiene que llegar a una raíz (decisión 8)
    assert [error.fila for error in errores] == en_el_ciclo
    assert all("ciclo" in error.mensaje for error in errores)


def test_buscar_errores_de_centros_da_uno_por_fila_en_el_orden_del_archivo() -> None:
    # Act: la fila 2 ya existe y además su tipo y su área no existen
    errores = _centros(
        _centro(2, "CC-1000", tipo="OTRO", area="XYZ"), _centro(3, "CC-1600"),
        _centro(4, "CC-1700", area="XYZ"),
    )
    # Assert: el de la fila 2 es el del código
    assert [error.fila for error in errores] == [2, 4]
    assert "CC-1000 ya existe" in errores[0].mensaje
