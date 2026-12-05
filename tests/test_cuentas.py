import pytest

from presupuesto.cuentas import Naturaleza, recibe_presupuesto, se_reparte

SE_PRESUPUESTAN = [Naturaleza.INGRESO, Naturaleza.COSTO, Naturaleza.GASTO]
SE_REPARTEN = [Naturaleza.COSTO, Naturaleza.GASTO]


@pytest.mark.parametrize(
    ("naturaleza", "esperado"),
    [
        (Naturaleza.INGRESO, True),
        (Naturaleza.COSTO, True),
        (Naturaleza.GASTO, True),
        (Naturaleza.ACTIVO, False),
        (Naturaleza.PASIVO, False),
        (Naturaleza.PATRIMONIO, False),
    ],
)
def test_recibe_presupuesto_cuenta_de_detalle_activa_depende_de_su_naturaleza(
    naturaleza: Naturaleza, esperado: bool
) -> None:
    # Act
    recibe = recibe_presupuesto(naturaleza, es_detalle=True, esta_activa=True)
    # Assert
    assert recibe is esperado


@pytest.mark.parametrize("naturaleza", SE_PRESUPUESTAN)
def test_recibe_presupuesto_cuenta_de_grupo_no_recibe(naturaleza: Naturaleza) -> None:
    # Arrange: 5 Gastos agrupa a 5204 Servicios en la nube; se presupuesta la hija
    # Act
    recibe = recibe_presupuesto(naturaleza, es_detalle=False, esta_activa=True)
    # Assert
    assert recibe is False


@pytest.mark.parametrize("naturaleza", SE_PRESUPUESTAN)
def test_recibe_presupuesto_cuenta_inactiva_no_recibe(naturaleza: Naturaleza) -> None:
    # Arrange: una cuenta que ya no se usa se inactiva, no se borra
    # Act
    recibe = recibe_presupuesto(naturaleza, es_detalle=True, esta_activa=False)
    # Assert
    assert recibe is False


def test_recibe_presupuesto_cuenta_de_grupo_inactiva_no_recibe() -> None:
    # Act
    recibe = recibe_presupuesto(Naturaleza.GASTO, es_detalle=False, esta_activa=False)
    # Assert
    assert recibe is False


@pytest.mark.parametrize(
    ("naturaleza", "esperado"),
    [
        (Naturaleza.GASTO, True),  # 5204 Servicios en la nube, por computadoras
        (Naturaleza.COSTO, True),
        (Naturaleza.INGRESO, False),  # una venta se queda en su CeBe
        (Naturaleza.ACTIVO, False),
        (Naturaleza.PASIVO, False),
        (Naturaleza.PATRIMONIO, False),
    ],
)
def test_se_reparte_cuenta_de_detalle_activa_depende_de_su_naturaleza(
    naturaleza: Naturaleza, esperado: bool
) -> None:
    # Act
    se_puede_repartir = se_reparte(naturaleza, es_detalle=True, esta_activa=True)
    # Assert
    assert se_puede_repartir is esperado


@pytest.mark.parametrize("naturaleza", SE_REPARTEN)
def test_se_reparte_cuenta_de_grupo_no_se_reparte(naturaleza: Naturaleza) -> None:
    # Arrange: 5 Gastos agrupa a 5204 Servicios en la nube; la regla es de la hija
    # Act
    se_puede_repartir = se_reparte(naturaleza, es_detalle=False, esta_activa=True)
    # Assert
    assert se_puede_repartir is False


@pytest.mark.parametrize("naturaleza", SE_REPARTEN)
def test_se_reparte_cuenta_inactiva_no_se_reparte(naturaleza: Naturaleza) -> None:
    # Arrange: una cuenta que ya no se usa no recibe reglas nuevas
    # Act
    se_puede_repartir = se_reparte(naturaleza, es_detalle=True, esta_activa=False)
    # Assert
    assert se_puede_repartir is False
