from decimal import Decimal

import pytest

from presupuesto.cierre import Motivo, Reparto, repartir_monto
from presupuesto.clasificacion import Destino, TipoCeco
from presupuesto.distribucion import Asignacion, MontoFijo, Pedazo, Receptor, Regla

D = Decimal

VENTAS = "1-1-02"
BODEGA = "1-1-03"
SUCURSAL_NORTE = "4-1-01"  # CeBe
AUDITORIA_EXTERNA = "8-1-01"  # institucional
TECNOLOGIA_COMPARTIDA = "9-1-01"  # genérico

AWS_60_40 = Regla(
    (
        Pedazo(D("60"), (Receptor(VENTAS, D("1")),)),
        Pedazo(D("40"), (Receptor(BODEGA, D("1")),)),
    )
)
VIGILANCIA_CON_FIJO = Regla(
    (Pedazo(D("100"), (Receptor(BODEGA, D("1")),)),),
    (MontoFijo(VENTAS, D("1000.00")),),
)


def en_un_solo_centro(centro: str, monto: str) -> tuple[Asignacion, ...]:
    return (Asignacion(centro, D(monto)),)


@pytest.mark.parametrize(
    ("centro", "tipo"),
    [(VENTAS, TipoCeco.ESPECIFICO), (SUCURSAL_NORTE, TipoCeco.CEBE)],
)
def test_repartir_monto_especifico_o_cebe_se_queda_directo_en_su_centro(
    centro: str, tipo: TipoCeco
) -> None:
    # Arrange: la papelería de Ventas; una venta de la sucursal
    # Act
    reparto = repartir_monto(centro, tipo, D("1500.00"), regla=None)
    # Assert
    assert reparto == Reparto(Destino.DIRECTO, en_un_solo_centro(centro, "1500.00"))


def test_repartir_monto_institucional_queda_centralizado_sin_aviso() -> None:
    # Arrange: la auditoría externa por política no se reparte (decisión 10)
    # Act
    reparto = repartir_monto(
        AUDITORIA_EXTERNA, TipoCeco.INSTITUCIONAL, D("8000.00"), regla=None
    )
    # Assert
    assert reparto == Reparto(
        Destino.CENTRALIZADO, en_un_solo_centro(AUDITORIA_EXTERNA, "8000.00")
    )


def test_repartir_monto_generico_sin_regla_queda_en_el_generico_y_avisa() -> None:
    # Arrange: un genérico nuevo que todavía no tiene regla (decisión 12)
    # Act
    reparto = repartir_monto(
        TECNOLOGIA_COMPARTIDA, TipoCeco.GENERICO, D("10000.00"), regla=None
    )
    # Assert
    assert reparto == Reparto(
        Destino.CENTRALIZADO,
        en_un_solo_centro(TECNOLOGIA_COMPARTIDA, "10000.00"),
        Motivo.SIN_REGLA,
    )


@pytest.mark.parametrize(
    ("monto", "a_ventas", "a_bodega"),
    [
        ("10000.00", "6000.00", "4000.00"),
        ("-1000.00", "-600.00", "-400.00"),  # nota de crédito de AWS
    ],
)
def test_repartir_monto_generico_con_regla_se_distribuye(
    monto: str, a_ventas: str, a_bodega: str
) -> None:
    # Act
    reparto = repartir_monto(
        TECNOLOGIA_COMPARTIDA, TipoCeco.GENERICO, D(monto), AWS_60_40
    )
    # Assert
    assert reparto == Reparto(
        Destino.DISTRIBUIDO,
        (Asignacion(VENTAS, D(a_ventas)), Asignacion(BODEGA, D(a_bodega))),
    )


@pytest.mark.parametrize("monto", ["999.99", "-500.00"])
def test_repartir_monto_que_no_alcanza_para_los_fijos_queda_en_el_generico_y_avisa(
    monto: str,
) -> None:
    # Arrange: el fijo de Ventas es L 1,000.00 (decisiones 17 y 45)
    # Act
    reparto = repartir_monto(
        TECNOLOGIA_COMPARTIDA, TipoCeco.GENERICO, D(monto), VIGILANCIA_CON_FIJO
    )
    # Assert
    assert reparto == Reparto(
        Destino.CENTRALIZADO,
        en_un_solo_centro(TECNOLOGIA_COMPARTIDA, monto),
        Motivo.NO_ALCANZA_PARA_LOS_FIJOS,
    )


def test_repartir_monto_que_alcanza_justo_para_los_fijos_se_distribuye() -> None:
    # Act
    reparto = repartir_monto(
        TECNOLOGIA_COMPARTIDA, TipoCeco.GENERICO, D("1000.00"), VIGILANCIA_CON_FIJO
    )
    # Assert
    assert reparto == Reparto(
        Destino.DISTRIBUIDO,
        (Asignacion(VENTAS, D("1000.00")), Asignacion(BODEGA, D("0.00"))),
    )


@pytest.mark.parametrize(
    "tipo", [TipoCeco.ESPECIFICO, TipoCeco.INSTITUCIONAL, TipoCeco.CEBE]
)
def test_repartir_monto_centro_que_no_es_generico_con_regla_lanza_error(
    tipo: TipoCeco,
) -> None:
    with pytest.raises(ValueError, match="no puede tener regla"):
        repartir_monto(VENTAS, tipo, D("1500.00"), AWS_60_40)


def test_repartir_monto_con_una_regla_sin_pedazos_lanza_error() -> None:
    # Arrange: una regla rota no se esconde como un monto que no alcanza
    with pytest.raises(ValueError, match="al menos un pedazo"):
        repartir_monto(
            TECNOLOGIA_COMPARTIDA, TipoCeco.GENERICO, D("1000.00"), Regla(())
        )


def test_repartir_monto_con_una_regla_rota_que_tiene_fijos_lanza_error() -> None:
    # Arrange: sin pedazos y con un fijo mayor que el monto; sigue siendo una regla rota
    regla_rota = Regla((), (MontoFijo(VENTAS, D("1000.00")),))
    with pytest.raises(ValueError, match="al menos un pedazo"):
        repartir_monto(
            TECNOLOGIA_COMPARTIDA, TipoCeco.GENERICO, D("500.00"), regla_rota
        )
