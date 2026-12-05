from decimal import Decimal

import pytest

from presupuesto.cuentas import Naturaleza
from presupuesto.lectura import Lectura, Umbrales, leer_ejecucion, porcentaje_ejecutado

D = Decimal

DE_INICIO = Umbrales()


def test_umbrales_de_inicio_son_100_y_90() -> None:
    # Arrange y Act: una empresa que no cambió sus umbrales (decisión 47)
    umbrales = Umbrales()
    # Assert
    assert umbrales == Umbrales(superior=D("100"), inferior=D("90"))


@pytest.mark.parametrize(
    ("presupuesto", "real", "esperado"),
    [
        ("1000.00", "1300.00", "130"),
        ("1000.00", "950.00", "95"),
        ("800.00", "200.00", "25"),
        ("1000.00", "-100.00", "-10"),  # una nota de crédito
        ("1000.00", "0.00", "0"),
    ],
)
def test_porcentaje_ejecutado_con_presupuesto_es_lo_real_entre_lo_presupuestado(
    presupuesto: str, real: str, esperado: str
) -> None:
    # Act
    porcentaje = porcentaje_ejecutado(D(presupuesto), D(real))
    # Assert
    assert porcentaje == D(esperado)


def test_porcentaje_ejecutado_no_redondea() -> None:
    # Arrange: L 1.00 de L 800.00 es el 0.125 %; con 2 decimales sería 0.12 o 0.13
    # Act
    porcentaje = porcentaje_ejecutado(D("800.00"), D("1.00"))
    # Assert
    assert porcentaje == D("0.125")


@pytest.mark.parametrize("real", ["10000.00", "0.00", "-100.00"])
def test_porcentaje_ejecutado_con_presupuesto_cero_queda_vacio(real: str) -> None:
    # Arrange: no se divide entre cero (decisión 100)
    # Act
    porcentaje = porcentaje_ejecutado(D("0.00"), D(real))
    # Assert
    assert porcentaje is None


@pytest.mark.parametrize(
    ("real", "esperada"),
    [
        ("1300.00", Lectura.SOBREGIRO),
        ("1000.01", Lectura.SOBREGIRO),
        ("1000.00", Lectura.DENTRO),  # el 100 % exacto es dentro
        ("950.00", Lectura.DENTRO),
        ("900.00", Lectura.DENTRO),  # el 90 % exacto es dentro
        ("899.99", Lectura.SUBEJECUCION),
        ("0.00", Lectura.SUBEJECUCION),
        ("-100.00", Lectura.SUBEJECUCION),  # una nota de crédito
    ],
)
def test_leer_ejecucion_de_un_gasto_con_los_umbrales_de_inicio(
    real: str, esperada: Lectura
) -> None:
    # Arrange: papelería con L 1,000.00 presupuestados en el mes
    # Act
    lectura = leer_ejecucion(Naturaleza.GASTO, D("1000.00"), D(real), DE_INICIO)
    # Assert
    assert lectura == esperada


@pytest.mark.parametrize(
    ("real", "esperada"),
    [
        ("1100.00", Lectura.SOBREGIRO),
        ("950.00", Lectura.DENTRO),
        ("500.00", Lectura.SUBEJECUCION),
    ],
)
def test_leer_ejecucion_de_un_costo_se_lee_como_un_gasto(
    real: str, esperada: Lectura
) -> None:
    # Arrange: materia prima con L 1,000.00 presupuestados
    # Act
    lectura = leer_ejecucion(Naturaleza.COSTO, D("1000.00"), D(real), DE_INICIO)
    # Assert
    assert lectura == esperada


@pytest.mark.parametrize(
    ("real", "esperada"),
    [
        ("12000.00", Lectura.MAYOR_INGRESO),
        ("10000.01", Lectura.MAYOR_INGRESO),
        ("10000.00", Lectura.DENTRO),
        ("9000.00", Lectura.DENTRO),
        ("8999.99", Lectura.MENOR_INGRESO),
        ("8000.00", Lectura.MENOR_INGRESO),
    ],
)
def test_leer_ejecucion_de_un_ingreso_va_al_reves_con_sus_palabras(
    real: str, esperada: Lectura
) -> None:
    # Arrange: Ventas presupuestó cobrar L 10,000.00 (decisiones 34 y 101)
    # Act
    lectura = leer_ejecucion(Naturaleza.INGRESO, D("10000.00"), D(real), DE_INICIO)
    # Assert
    assert lectura == esperada


@pytest.mark.parametrize(
    ("naturaleza", "real", "esperada"),
    [
        (Naturaleza.GASTO, "10000.00", Lectura.SOBREGIRO),
        (Naturaleza.COSTO, "0.01", Lectura.SOBREGIRO),
        (Naturaleza.INGRESO, "500.00", Lectura.MAYOR_INGRESO),
        (Naturaleza.GASTO, "0.00", Lectura.DENTRO),
        (Naturaleza.INGRESO, "0.00", Lectura.DENTRO),
        (Naturaleza.GASTO, "-100.00", Lectura.DENTRO),  # una nota de crédito
        (Naturaleza.INGRESO, "-100.00", Lectura.DENTRO),  # una devolución
    ],
)
def test_leer_ejecucion_con_presupuesto_cero_sale_de_lo_real(
    naturaleza: Naturaleza, real: str, esperada: Lectura
) -> None:
    # Arrange: una cuenta sin presupuesto ese mes (decisión 100)
    # Act
    lectura = leer_ejecucion(naturaleza, D("0.00"), D(real), DE_INICIO)
    # Assert
    assert lectura == esperada


@pytest.mark.parametrize(
    ("real", "esperada"),
    [
        ("1100.01", Lectura.SOBREGIRO),
        ("1100.00", Lectura.DENTRO),
        ("1050.00", Lectura.DENTRO),  # con los de inicio sería sobregiro
        ("850.00", Lectura.DENTRO),  # con los de inicio sería subejecución
        ("800.00", Lectura.DENTRO),
        ("799.99", Lectura.SUBEJECUCION),
    ],
)
def test_leer_ejecucion_usa_los_umbrales_de_la_empresa(
    real: str, esperada: Lectura
) -> None:
    # Arrange: una empresa que tolera del 80 % al 110 % (decisión 47)
    umbrales = Umbrales(superior=D("110"), inferior=D("80"))
    # Act
    lectura = leer_ejecucion(Naturaleza.GASTO, D("1000.00"), D(real), umbrales)
    # Assert
    assert lectura == esperada


@pytest.mark.parametrize(
    "naturaleza", [Naturaleza.ACTIVO, Naturaleza.PASIVO, Naturaleza.PATRIMONIO]
)
def test_leer_ejecucion_de_una_cuenta_que_no_se_presupuesta_lanza_error(
    naturaleza: Naturaleza,
) -> None:
    # Arrange: solo ingresos, costos y gastos llevan presupuesto (decisión 34)
    # Act y Assert
    with pytest.raises(ValueError, match="no se presupuesta"):
        leer_ejecucion(naturaleza, D("1000.00"), D("1000.00"), DE_INICIO)
