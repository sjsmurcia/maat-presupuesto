"""La importación del presupuesto: qué filas del archivo entran al borrador (35 y 40)."""

from decimal import Decimal

import pytest

from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import Naturaleza
from presupuesto.importacion import (
    Clave,
    FilaDelPresupuesto,
    LecturaDelPresupuesto,
    leer_presupuesto,
)
from presupuesto.real import CuentaDelCatalogo, ErrorDeFila

CUENTAS = {
    "5201": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=True, esta_activa=True),
    "6101": CuentaDelCatalogo(Naturaleza.COSTO, es_detalle=True, esta_activa=True),
    "4101": CuentaDelCatalogo(Naturaleza.INGRESO, es_detalle=True, esta_activa=True),
    "1101": CuentaDelCatalogo(Naturaleza.ACTIVO, es_detalle=True, esta_activa=True),
    "5": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=False, esta_activa=True),
    "5299": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=True, esta_activa=False),
}
AREAS = {"TI": True, "VTA": True, "BOD": False}  # Bodega está inactiva
CENTROS = {  # solo los activos: uno inactivo no recibe (decisiones 74 y 86)
    "CC-1920": TipoCeco.GENERICO,
    "CC-1600": TipoCeco.ESPECIFICO,
    "CC-1000": TipoCeco.INSTITUCIONAL,
    "CB-0100": TipoCeco.CEBE,
}
DOCE_MESES = (Decimal("100.00"),) * 12
LICENCIAS = ("5201", "Licencias de diseño", "TI")
# La misma línea con una sola cosa distinta ya no es la misma (decisión 35).
OTRAS_LINEAS = [
    ("6101", "Licencias de diseño", "TI"),
    ("5201", "Licencias de dibujo", "TI"),
    ("5201", "Licencias de diseño", "VTA"),
]


def _fila(
    numero: int = 2,
    cuenta: str = "5201",
    descripcion: str = "Licencias de diseño",
    responsable: str = "TI",
    generico: str | None = None,
    montos: tuple[Decimal, ...] = DOCE_MESES,
) -> FilaDelPresupuesto:
    return FilaDelPresupuesto(numero, cuenta, descripcion, responsable, generico, montos)


def _leer(
    *filas: FilaDelPresupuesto, existentes: frozenset[Clave] = frozenset()
) -> LecturaDelPresupuesto:
    return leer_presupuesto(list(filas), CUENTAS, AREAS, CENTROS, existentes)


def _unico_error(lectura: LecturaDelPresupuesto) -> ErrorDeFila:
    assert lectura.lineas == ()
    assert len(lectura.errores) == 1
    return lectura.errores[0]


def test_leer_presupuesto_una_fila_valida_entra_como_linea() -> None:
    # Arrange
    fila = _fila()
    # Act
    lectura = _leer(fila)
    # Assert
    assert lectura == LecturaDelPresupuesto(lineas=(fila,), errores=())


@pytest.mark.parametrize("cuenta", ["5201", "6101", "4101"])
def test_leer_presupuesto_con_una_cuenta_de_gasto_costo_o_ingreso_la_acepta(cuenta: str) -> None:
    # Arrange: la v1 presupuesta ingresos, costos y gastos (decisión 34)
    fila = _fila(cuenta=cuenta)
    # Act
    lectura = _leer(fila)
    # Assert
    assert lectura == LecturaDelPresupuesto(lineas=(fila,), errores=())


@pytest.mark.parametrize("cuenta", ["5201", "6101"])
def test_leer_presupuesto_un_gasto_o_costo_compartido_con_su_generico_entra(cuenta: str) -> None:
    # Arrange: la línea dice de qué genérico es (decisión 29)
    fila = _fila(cuenta=cuenta, generico="CC-1920")
    # Act
    lectura = _leer(fila)
    # Assert
    assert lectura == LecturaDelPresupuesto(lineas=(fila,), errores=())


def test_leer_presupuesto_una_cuenta_que_no_esta_en_el_catalogo_es_error() -> None:
    # Act
    error = _unico_error(_leer(_fila(cuenta="5999")))
    # Assert
    assert error.fila == 2
    assert "La cuenta 5999 no está en el catálogo" in error.mensaje


@pytest.mark.parametrize("cuenta", ["5", "5299", "1101"])  # de grupo, inactiva y de balance
def test_leer_presupuesto_una_cuenta_que_no_recibe_presupuesto_es_error(cuenta: str) -> None:
    # Act
    error = _unico_error(_leer(_fila(cuenta=cuenta)))
    # Assert
    assert error.fila == 2
    assert f"La cuenta {cuenta} no recibe presupuesto" in error.mensaje


def test_leer_presupuesto_un_area_que_no_existe_es_error() -> None:
    # Act: las plantillas nombran el área por su código (decisión 49)
    error = _unico_error(_leer(_fila(responsable="MKT")))
    # Assert
    assert error.fila == 2
    assert "El área MKT no es de esta empresa" in error.mensaje


def test_leer_presupuesto_un_area_inactiva_es_error() -> None:
    # Act: un área inactiva ya no recibe líneas nuevas (decisión 58)
    error = _unico_error(_leer(_fila(responsable="BOD")))
    # Assert
    assert error.fila == 2
    assert "El área BOD está inactiva" in error.mensaje


@pytest.mark.parametrize("generico", ["CC-1600", "CC-1000", "CB-0100", "CC-9999"])
def test_leer_presupuesto_un_generico_que_no_es_un_centro_generico_es_error(
    generico: str,
) -> None:
    # Act: específico, institucional, CeBe y uno que no existe o está inactivo
    error = _unico_error(_leer(_fila(generico=generico)))
    # Assert
    assert error.fila == 2
    assert f"El centro {generico} no es un genérico activo" in error.mensaje


def test_leer_presupuesto_un_ingreso_con_generico_es_error() -> None:
    # Act: los ingresos no se reparten (decisión 85), así que no llevan genérico
    error = _unico_error(_leer(_fila(cuenta="4101", generico="CC-1920")))
    # Assert
    assert error.fila == 2
    assert "La cuenta 4101 no se reparte" in error.mensaje


@pytest.mark.parametrize("mes", [0, 11])  # enero y diciembre
def test_leer_presupuesto_un_monto_con_mas_de_2_decimales_es_error(mes: int) -> None:
    # Arrange: el dinero lleva 2 decimales (decisión 4)
    montos = list(DOCE_MESES)
    montos[mes] = Decimal("100.005")
    # Act
    error = _unico_error(_leer(_fila(montos=tuple(montos))))
    # Assert
    assert error.fila == 2
    assert "más de 2 decimales" in error.mensaje


def test_leer_presupuesto_un_monto_negativo_es_error_que_dice_su_mes() -> None:
    # Arrange: marzo en negativo (decisión 127)
    montos = list(DOCE_MESES)
    montos[2] = Decimal("-100.00")
    # Act
    error = _unico_error(_leer(_fila(montos=tuple(montos))))
    # Assert
    assert error.fila == 2
    assert "El monto de marzo no puede ser negativo" in error.mensaje


def test_leer_presupuesto_una_linea_repetida_en_el_archivo_es_error_de_la_segunda() -> None:
    # Act: misma cuenta, descripción y responsable (decisión 35)
    lectura = _leer(_fila(numero=2), _fila(numero=3))
    # Assert: la primera entra y la segunda dice dónde está la otra
    assert [fila.numero for fila in lectura.lineas] == [2]
    assert len(lectura.errores) == 1
    assert lectura.errores[0].fila == 3
    assert "ya está en la fila 2" in lectura.errores[0].mensaje


def test_leer_presupuesto_una_linea_que_ya_tiene_el_borrador_es_error() -> None:
    # Act: cada archivo agrega sus líneas al borrador (decisión 35)
    error = _unico_error(_leer(_fila(), existentes=frozenset({LICENCIAS})))
    # Assert
    assert error.fila == 2
    assert "ya está en el borrador" in error.mensaje


@pytest.mark.parametrize(("cuenta", "descripcion", "responsable"), OTRAS_LINEAS)
def test_leer_presupuesto_otra_cuenta_descripcion_o_responsable_en_el_archivo_no_es_repetida(
    cuenta: str, descripcion: str, responsable: str
) -> None:
    # Arrange
    otra = _fila(numero=3, cuenta=cuenta, descripcion=descripcion, responsable=responsable)
    # Act
    lectura = _leer(_fila(numero=2), otra)
    # Assert
    assert ([fila.numero for fila in lectura.lineas], lectura.errores) == ([2, 3], ())


@pytest.mark.parametrize(("cuenta", "descripcion", "responsable"), OTRAS_LINEAS)
def test_leer_presupuesto_otra_cuenta_descripcion_o_responsable_que_el_borrador_entra(
    cuenta: str, descripcion: str, responsable: str
) -> None:
    # Arrange
    fila = _fila(cuenta=cuenta, descripcion=descripcion, responsable=responsable)
    # Act
    lectura = _leer(fila, existentes=frozenset({LICENCIAS}))
    # Assert
    assert lectura == LecturaDelPresupuesto(lineas=(fila,), errores=())


def test_leer_presupuesto_junta_los_errores_de_todas_las_filas() -> None:
    # Act: la 2 y la 4 tienen error, la 3 está bien
    lectura = _leer(
        _fila(numero=2, cuenta="5999"),
        _fila(numero=3),
        _fila(numero=4, responsable="BOD"),
    )
    # Assert
    assert [error.fila for error in lectura.errores] == [2, 4]
    assert [fila.numero for fila in lectura.lineas] == [3]


def test_leer_presupuesto_sin_filas_no_da_nada() -> None:
    # Act
    lectura = _leer()
    # Assert
    assert lectura == LecturaDelPresupuesto(lineas=(), errores=())
