import pytest

from presupuesto.clasificacion import (
    Destino,
    TipoCeco,
    clasificar_movimiento,
    recibe_de_una_regla,
)


@pytest.mark.parametrize(
    ("tipo", "tiene_regla", "esperado"),
    [
        (TipoCeco.ESPECIFICO, False, Destino.DIRECTO),  # papelería de Ventas
        (TipoCeco.GENERICO, True, Destino.DISTRIBUIDO),  # AWS por computadoras
        (TipoCeco.GENERICO, False, Destino.CENTRALIZADO),  # CeCo nuevo, sin regla todavía
        (TipoCeco.INSTITUCIONAL, False, Destino.CENTRALIZADO),  # auditoría externa
        (TipoCeco.CEBE, False, Destino.DIRECTO),  # venta de la sucursal, en su CeBe
    ],
)
def test_clasificar_movimiento_segun_tipo_y_regla_da_su_destino(
    tipo: TipoCeco, tiene_regla: bool, esperado: Destino
) -> None:
    # Act
    destino = clasificar_movimiento(tipo, tiene_regla)
    # Assert
    assert destino is esperado


@pytest.mark.parametrize(
    "tipo", [TipoCeco.ESPECIFICO, TipoCeco.INSTITUCIONAL, TipoCeco.CEBE]
)
def test_clasificar_movimiento_ceco_que_no_se_reparte_con_regla_lanza_value_error(
    tipo: TipoCeco,
) -> None:
    with pytest.raises(ValueError, match="no puede tener regla"):
        clasificar_movimiento(tipo, tiene_regla=True)


@pytest.mark.parametrize("tipo", [TipoCeco.ESPECIFICO, TipoCeco.INSTITUCIONAL])
def test_recibe_de_una_regla_especifico_o_institucional_recibe(tipo: TipoCeco) -> None:
    # Arrange: Ventas recibe su parte de AWS; Auditoría interna también
    # Act
    recibe = recibe_de_una_regla(tipo)
    # Assert
    assert recibe is True


@pytest.mark.parametrize("tipo", [TipoCeco.GENERICO, TipoCeco.CEBE])
def test_recibe_de_una_regla_generico_o_cebe_no_recibe(tipo: TipoCeco) -> None:
    # Arrange: de un genérico a otro el reparto daría vueltas; un CeBe es de ingresos
    # Act
    recibe = recibe_de_una_regla(tipo)
    # Assert
    assert recibe is False
