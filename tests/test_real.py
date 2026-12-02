from datetime import date
from decimal import Decimal

import pytest

from presupuesto.cuentas import Naturaleza
from presupuesto.real import (
    CuentaDelCatalogo,
    FilaDelReal,
    LecturaDelReal,
    Movimiento,
    leer_real,
)

ANIO, MES = 2027, 3
CUENTAS = {
    "5201": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=True, esta_activa=True),
    "6101": CuentaDelCatalogo(Naturaleza.COSTO, es_detalle=True, esta_activa=True),
    "4101": CuentaDelCatalogo(Naturaleza.INGRESO, es_detalle=True, esta_activa=True),
    "1101": CuentaDelCatalogo(Naturaleza.ACTIVO, es_detalle=True, esta_activa=True),
    "2101": CuentaDelCatalogo(Naturaleza.PASIVO, es_detalle=True, esta_activa=True),
    "3101": CuentaDelCatalogo(Naturaleza.PATRIMONIO, es_detalle=True, esta_activa=True),
    "5": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=False, esta_activa=True),
    "5299": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=True, esta_activa=False),
}
CENTROS = frozenset({"CC-1910", "CB-0100"})


def _fila(
    numero: int = 2,
    fecha: date = date(2027, 3, 15),
    cuenta: str = "5201",
    centro: str | None = "CC-1910",
    debe: str = "1000.00",
    haber: str = "0.00",
) -> FilaDelReal:
    return FilaDelReal(numero, fecha, cuenta, centro, Decimal(debe), Decimal(haber))


def _leer(*filas: FilaDelReal) -> LecturaDelReal:
    return leer_real(list(filas), CUENTAS, CENTROS, ANIO, MES)


def _unico_error(lectura: LecturaDelReal) -> tuple[int, str]:
    assert len(lectura.errores) == 1
    return lectura.errores[0].fila, lectura.errores[0].mensaje


def test_leer_real_un_gasto_con_su_centro_da_un_movimiento() -> None:
    # Act
    lectura = _leer(_fila())
    # Assert
    assert lectura == LecturaDelReal(
        movimientos=(Movimiento(2, "5201", "CC-1910", Decimal("1000.00")),),
        ignoradas=0,
        errores=(),
    )


@pytest.mark.parametrize(
    ("cuenta", "centro", "debe", "haber", "esperado"),
    [
        ("5201", "CC-1910", "1000.00", "0.00", "1000.00"),
        ("5201", "CC-1910", "0.00", "200.00", "-200.00"),  # una nota de crédito resta
        ("6101", "CC-1910", "300.00", "0.00", "300.00"),
        ("4101", "CB-0100", "0.00", "5000.00", "5000.00"),
        ("4101", "CB-0100", "100.00", "0.00", "-100.00"),  # una devolución resta
    ],
)
def test_leer_real_el_monto_sale_del_saldo_natural_de_la_cuenta(
    cuenta: str, centro: str, debe: str, haber: str, esperado: str
) -> None:
    # Act
    lectura = _leer(_fila(cuenta=cuenta, centro=centro, debe=debe, haber=haber))
    # Assert
    assert [movimiento.monto for movimiento in lectura.movimientos] == [Decimal(esperado)]


def test_leer_real_las_cuentas_de_balance_se_ignoran_y_se_cuentan() -> None:
    # Act
    lectura = _leer(
        _fila(numero=2, cuenta="1101", centro=None, debe="0.00", haber="1000.00"),
        _fila(numero=3, cuenta="2101", centro=None),
        _fila(numero=4, cuenta="3101", centro="CC-1910"),
    )
    # Assert
    assert lectura == LecturaDelReal(movimientos=(), ignoradas=3, errores=())


def test_leer_real_un_asiento_completo_toma_el_gasto_e_ignora_el_banco() -> None:
    # Act: el pago de la luz, con su contrapartida en bancos
    lectura = _leer(
        _fila(numero=2, cuenta="5201", centro="CC-1910", debe="1000.00"),
        _fila(numero=3, cuenta="1101", centro=None, debe="0.00", haber="1000.00"),
    )
    # Assert
    assert lectura.movimientos == (Movimiento(2, "5201", "CC-1910", Decimal("1000.00")),)
    assert (lectura.ignoradas, lectura.errores) == (1, ())


@pytest.mark.parametrize(
    ("cuenta", "fecha"),
    [
        ("5201", date(2027, 2, 28)),
        ("5201", date(2027, 4, 1)),
        ("5201", date(2026, 3, 15)),
        ("1101", date(2027, 4, 1)),  # también una contrapartida
    ],
)
def test_leer_real_una_fila_con_fecha_de_otro_mes_es_error(cuenta: str, fecha: date) -> None:
    # Act
    lectura = _leer(_fila(fecha=fecha, cuenta=cuenta))
    # Assert
    fila, mensaje = _unico_error(lectura)
    assert fila == 2
    assert "el archivo es del mes 3/2027" in mensaje


def test_leer_real_una_cuenta_que_no_esta_en_el_catalogo_es_error() -> None:
    # Act
    lectura = _leer(_fila(cuenta="5999"))
    # Assert
    fila, mensaje = _unico_error(lectura)
    assert (fila, "5999" in mensaje, "no está en el catálogo" in mensaje) == (2, True, True)


@pytest.mark.parametrize(
    ("cuenta", "esperado"),
    [("5", "es de grupo"), ("5299", "está inactiva")],
)
def test_leer_real_una_cuenta_de_resultados_de_grupo_o_inactiva_es_error(
    cuenta: str, esperado: str
) -> None:
    # Act
    lectura = _leer(_fila(cuenta=cuenta))
    # Assert
    fila, mensaje = _unico_error(lectura)
    assert (fila, esperado in mensaje) == (2, True)


@pytest.mark.parametrize("centro", [None, ""])
def test_leer_real_un_gasto_sin_centro_es_error(centro: str | None) -> None:
    # Act
    lectura = _leer(_fila(centro=centro))
    # Assert
    fila, mensaje = _unico_error(lectura)
    assert (fila, "lleva centro de costo" in mensaje) == (2, True)


def test_leer_real_un_centro_que_no_existe_es_error() -> None:
    # Act
    lectura = _leer(_fila(centro="CC-9999"))
    # Assert
    fila, mensaje = _unico_error(lectura)
    assert (fila, "CC-9999" in mensaje, "no existe" in mensaje) == (2, True, True)


@pytest.mark.parametrize(
    ("debe", "haber", "esperado"),
    [
        ("-5.00", "0.00", "no pueden ser negativos"),
        ("0.00", "-5.00", "no pueden ser negativos"),
        ("1.005", "0.00", "más de 2 decimales"),
        ("0.00", "2.001", "más de 2 decimales"),
    ],
)
def test_leer_real_un_debe_o_un_haber_invalido_es_error(
    debe: str, haber: str, esperado: str
) -> None:
    # Act
    lectura = _leer(_fila(debe=debe, haber=haber))
    # Assert
    fila, mensaje = _unico_error(lectura)
    assert (fila, esperado in mensaje) == (2, True)


def test_leer_real_junta_los_errores_de_todas_las_filas() -> None:
    # Act: la 2 y la 4 tienen error, la 3 está bien
    lectura = _leer(
        _fila(numero=2, cuenta="5999"),
        _fila(numero=3),
        _fila(numero=4, centro=None),
    )
    # Assert
    assert [error.fila for error in lectura.errores] == [2, 4]
    assert [movimiento.fila for movimiento in lectura.movimientos] == [3]


def test_leer_real_sin_filas_no_da_nada() -> None:
    # Act
    lectura = _leer()
    # Assert
    assert lectura == LecturaDelReal(movimientos=(), ignoradas=0, errores=())
