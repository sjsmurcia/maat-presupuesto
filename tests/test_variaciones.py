from decimal import Decimal

import pytest

from presupuesto.variaciones import elegir_mayores_variaciones

D = Decimal


def test_elegir_mayores_variaciones_ordena_por_el_monto_sin_importar_el_signo() -> None:
    # Arrange: un ahorro grande pesa más que un sobregiro chico (decisión 106)
    variaciones = {
        "6105": D("28400.00"), "6120": D("-4150.00"), "6310": D("-14900.00"),
        "6410": D("12300.00"),
    }
    # Act
    mayores = elegir_mayores_variaciones(variaciones)
    # Assert
    assert mayores == ["6105", "6310", "6410", "6120"]


def test_elegir_mayores_variaciones_con_mas_de_cinco_trae_solo_las_cinco_mayores() -> None:
    # Arrange: de la 6101 con L 100.00 a la 6107 con L 700.00
    variaciones = {f"61{numero:02}": D(numero * 100) for numero in range(1, 8)}
    # Act
    mayores = elegir_mayores_variaciones(variaciones)
    # Assert
    assert mayores == ["6107", "6106", "6105", "6104", "6103"]


def test_elegir_mayores_variaciones_con_el_mismo_monto_desempata_por_codigo() -> None:
    # Arrange: tres cuentas que se apartaron L 500.00, en desorden
    variaciones = {"6120": D("500.00"), "6105": D("-500.00"), "6110": D("500.00")}
    # Act
    mayores = elegir_mayores_variaciones(variaciones)
    # Assert
    assert mayores == ["6105", "6110", "6120"]


@pytest.mark.parametrize("cero", ["0.00", "0", "-0.00"])
def test_elegir_mayores_variaciones_sin_variacion_no_trae_la_cuenta(cero: str) -> None:
    # Arrange: la 6105 gastó justo lo presupuestado
    variaciones = {"6105": D(cero), "6120": D("10.00")}
    # Act
    mayores = elegir_mayores_variaciones(variaciones)
    # Assert
    assert mayores == ["6120"]


def test_elegir_mayores_variaciones_sin_cuentas_devuelve_una_lista_vacia() -> None:
    # Act
    mayores = elegir_mayores_variaciones({})
    # Assert
    assert mayores == []
