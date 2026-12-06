"""Los ajustes del presupuesto aprobado: traslados, aumentos y rebajas (32, 58 y 111 a 120)."""

from collections.abc import Mapping
from decimal import Decimal

import pytest

from presupuesto.ajustes import (
    Ajuste,
    EstadoDelAjuste,
    MovimientoDeAjuste,
    TipoDeAjuste,
    ajuste_al_reves,
    calcular_vigente,
    validar_ajuste,
    validar_cuatro_ojos,
)
from presupuesto.cuentas import Naturaleza

D = Decimal
TRASLADO, AUMENTO, REBAJA = TipoDeAjuste.TRASLADO, TipoDeAjuste.AUMENTO, TipoDeAjuste.REBAJA
PENDIENTE, APROBADO, RECHAZADO = (
    EstadoDelAjuste.PENDIENTE, EstadoDelAjuste.APROBADO, EstadoDelAjuste.RECHAZADO,
)

# La nube de TI y la de Ventas son gasto, la mercadería es costo y el contado es ingreso.
NUBE_TI = "5204-nube-ti"
NUBE_VENTAS = "5204-nube-ventas"
MERCADERIA = "6101-mercaderia"
CONTADO = "4101-contado"
NUEVA = "5204-nube-nueva"  # creada por un ajuste: no tiene original (decisión 114)
MARKETING = "5204-nube-marketing"  # su área se inactivó: puede dar, pero no recibir (58 y 120)
NATURALEZAS = {
    NUBE_TI: Naturaleza.GASTO, NUBE_VENTAS: Naturaleza.GASTO, NUEVA: Naturaleza.GASTO,
    MARKETING: Naturaleza.GASTO, MERCADERIA: Naturaleza.COSTO, CONTADO: Naturaleza.INGRESO,
}
INACTIVAS: Mapping[str, str] = {MARKETING: "el área MKT"}
ULTIMO_MES_CERRADO = 2  # marzo es el mes abierto
VIGENTE = {
    (NUBE_TI, 3): D("1000.00"), (NUBE_TI, 4): D("1000.00"), (NUBE_VENTAS, 3): D("500.00"),
    (MERCADERIA, 3): D("2000.00"), (CONTADO, 3): D("8000.00"), (MARKETING, 3): D("400.00"),
}


def _ajuste(
    tipo: TipoDeAjuste, *movimientos: tuple[str, int, str], estado: EstadoDelAjuste = PENDIENTE
) -> Ajuste:
    convertidos = tuple(
        MovimientoDeAjuste(linea, mes, D(monto)) for linea, mes, monto in movimientos
    )
    return Ajuste(tipo, convertidos, estado)


def _validar(ajuste: Ajuste) -> None:
    validar_ajuste(ajuste, NATURALEZAS, VIGENTE, ULTIMO_MES_CERRADO, INACTIVAS)


@pytest.mark.parametrize(
    "ajuste",
    [
        _ajuste(TRASLADO, (NUBE_TI, 3, "-300.00"), (NUBE_VENTAS, 3, "300.00")),  # entre áreas
        _ajuste(TRASLADO, (NUBE_TI, 3, "-300.00"), (NUBE_TI, 7, "300.00")),  # entre meses
        _ajuste(  # el que da y los que reciben (decisión 117)
            TRASLADO, (NUBE_TI, 4, "-300.00"), (NUBE_VENTAS, 5, "100.00"), (NUBE_TI, 6, "200.00")
        ),
        _ajuste(AUMENTO, (NUBE_TI, 3, "250.00"), (NUBE_TI, 12, "250.00")),
        _ajuste(AUMENTO, (NUEVA, 3, "100.00")),
        _ajuste(REBAJA, (MERCADERIA, 3, "-500.00")),
    ],
)
def test_validar_ajuste_que_cuadra_con_su_tipo_no_lanza(ajuste: Ajuste) -> None:
    # Act / Assert: no lanza
    _validar(ajuste)


@pytest.mark.parametrize("tipo", list(TipoDeAjuste))
def test_validar_ajuste_sin_movimientos_lanza_error(tipo: TipoDeAjuste) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="al menos un movimiento"):
        _validar(_ajuste(tipo))


@pytest.mark.parametrize(
    "movimientos",
    [
        ((NUBE_TI, 3, "-300.00"), (NUBE_VENTAS, 3, "200.00")),
        ((NUBE_TI, 3, "-300.00"), (NUBE_VENTAS, 3, "300.01")),
        ((NUBE_VENTAS, 3, "100.00"),),  # solo recibe: eso es un aumento
    ],
)
def test_validar_ajuste_traslado_que_no_suma_cero_lanza_error(
    movimientos: tuple[tuple[str, int, str], ...],
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="suman cero"):
        _validar(_ajuste(TRASLADO, *movimientos))


@pytest.mark.parametrize(
    "movimientos",
    [
        ((NUBE_TI, 3, "-300.00"), (NUBE_VENTAS, 3, "300.00"), (NUBE_TI, 4, "0.00")),
        ((NUBE_TI, 3, "0.00"),),
    ],
)
def test_validar_ajuste_traslado_con_un_movimiento_en_cero_lanza_error(
    movimientos: tuple[tuple[str, int, str], ...],
) -> None:
    # Act / Assert: un traslado mueve un monto, y un cero no mueve nada (decisión 111)
    with pytest.raises(ValueError, match="en cero no mueve nada"):
        _validar(_ajuste(TRASLADO, *movimientos))


@pytest.mark.parametrize(
    ("tipo", "marzo", "abril", "mensaje"),
    [
        (AUMENTO, "100.00", "-100.00", "todos los movimientos suben"),
        (AUMENTO, "100.00", "0.00", "todos los movimientos suben"),
        (REBAJA, "-100.00", "100.00", "todos los movimientos bajan"),
        (REBAJA, "-100.00", "0.00", "todos los movimientos bajan"),
    ],
)
def test_validar_ajuste_aumento_o_rebaja_con_un_movimiento_en_otro_sentido_lanza_error(
    tipo: TipoDeAjuste, marzo: str, abril: str, mensaje: str
) -> None:
    # Arrange: marzo va en el sentido de su tipo y abril no
    ajuste = _ajuste(tipo, (NUBE_TI, 3, marzo), (NUBE_TI, 4, abril))
    # Act / Assert
    with pytest.raises(ValueError, match=mensaje):
        _validar(ajuste)


@pytest.mark.parametrize(
    "ajuste",
    [
        _ajuste(TRASLADO, (NUBE_TI, 3, "-300.00"), (MERCADERIA, 3, "300.00")),  # gasto a costo
        _ajuste(TRASLADO, (CONTADO, 3, "-300.00"), (NUBE_TI, 3, "300.00")),  # ingreso a gasto
        _ajuste(AUMENTO, (NUBE_TI, 3, "100.00"), (CONTADO, 3, "100.00")),
    ],
)
def test_validar_ajuste_con_lineas_de_distinta_naturaleza_lanza_error(ajuste: Ajuste) -> None:
    # Act / Assert: un ingreso nunca se vuelve gasto (decisión 111)
    with pytest.raises(ValueError, match="una sola naturaleza"):
        _validar(ajuste)


@pytest.mark.parametrize("mes", [2, 1, 0, 13])
def test_validar_ajuste_en_un_mes_cerrado_o_fuera_del_anio_lanza_error(mes: int) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match=f"El mes {mes} no está abierto"):
        _validar(_ajuste(AUMENTO, (NUBE_TI, mes, "100.00")))


def test_validar_ajuste_traslado_que_recibe_en_un_mes_cerrado_lanza_error() -> None:
    # Arrange: da en marzo, que está abierto, y recibe en febrero, que ya se cerró
    ajuste = _ajuste(TRASLADO, (NUBE_TI, 3, "-100.00"), (NUBE_TI, 2, "100.00"))
    # Act / Assert
    with pytest.raises(ValueError, match="El mes 2 no está abierto"):
        _validar(ajuste)


@pytest.mark.parametrize(
    "ajuste",
    [
        _ajuste(REBAJA, (NUBE_TI, 3, "-1000.00")),
        _ajuste(TRASLADO, (NUBE_VENTAS, 3, "-500.00"), (NUBE_TI, 3, "500.00")),
    ],
)
def test_validar_ajuste_que_deja_una_linea_en_cero_no_lanza(ajuste: Ajuste) -> None:
    # Act / Assert: no lanza, aunque quede por debajo de lo real (decisión 112)
    _validar(ajuste)


@pytest.mark.parametrize(
    ("ajuste", "linea", "mes"),
    [
        (_ajuste(REBAJA, (NUBE_TI, 3, "-1000.01")), NUBE_TI, 3),
        (_ajuste(TRASLADO, (NUBE_VENTAS, 3, "-600.00"), (NUBE_TI, 3, "600.00")), NUBE_VENTAS, 3),
        # sin vigente en ese mes, la línea parte de cero
        (_ajuste(TRASLADO, (NUBE_TI, 5, "-1.00"), (NUBE_TI, 3, "1.00")), NUBE_TI, 5),
        # dos movimientos de la misma línea y mes se suman
        (_ajuste(REBAJA, (NUBE_TI, 3, "-600.00"), (NUBE_TI, 3, "-600.00")), NUBE_TI, 3),
    ],
)
def test_validar_ajuste_que_deja_una_linea_en_negativo_lanza_error(
    ajuste: Ajuste, linea: str, mes: int
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match=f"{linea} quedaría en negativo en el mes {mes}"):
        _validar(ajuste)


@pytest.mark.parametrize(
    "ajuste",
    [
        _ajuste(AUMENTO, (MARKETING, 3, "100.00")),
        _ajuste(TRASLADO, (NUBE_TI, 3, "-100.00"), (MARKETING, 3, "100.00")),
        _ajuste(TRASLADO, (MARKETING, 3, "-100.00"), (MARKETING, 4, "100.00")),  # entre sus meses
    ],
)
def test_validar_ajuste_que_le_da_a_una_linea_inactiva_lanza_error_que_nombra_lo_inactivo(
    ajuste: Ajuste,
) -> None:
    # Act / Assert: lo inactivo no recibe nada nuevo (decisiones 58 y 120)
    mensaje = f"{MARKETING} puede dar, pero no recibir: el área MKT está inactiva"
    with pytest.raises(ValueError, match=mensaje):
        _validar(ajuste)


@pytest.mark.parametrize(
    "ajuste",
    [
        _ajuste(REBAJA, (MARKETING, 3, "-400.00")),
        _ajuste(TRASLADO, (MARKETING, 3, "-100.00"), (NUBE_TI, 3, "100.00")),
    ],
)
def test_validar_ajuste_que_le_quita_a_una_linea_inactiva_no_lanza(ajuste: Ajuste) -> None:
    # Act / Assert: lo que ya tiene se puede rebajar o trasladar a otra línea (decisión 58)
    _validar(ajuste)


def test_validar_cuatro_ojos_con_otro_usuario_no_lanza() -> None:
    # Act / Assert: no lanza
    validar_cuatro_ojos("analista-1", "analista-2")


def test_validar_cuatro_ojos_con_quien_lo_registro_lanza_error() -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="no lo puede aprobar ni rechazar"):
        validar_cuatro_ojos("analista-1", "analista-1")


@pytest.mark.parametrize(
    ("ajuste", "esperado"),
    [
        (
            _ajuste(TRASLADO, (NUBE_TI, 3, "-300.00"), (NUBE_VENTAS, 4, "300.00"), estado=APROBADO),
            _ajuste(TRASLADO, (NUBE_TI, 3, "300.00"), (NUBE_VENTAS, 4, "-300.00")),
        ),
        (
            _ajuste(AUMENTO, (NUBE_TI, 3, "250.00"), estado=APROBADO),
            _ajuste(REBAJA, (NUBE_TI, 3, "-250.00")),
        ),
        (
            _ajuste(REBAJA, (MERCADERIA, 5, "-500.00"), estado=APROBADO),
            _ajuste(AUMENTO, (MERCADERIA, 5, "500.00")),
        ),
    ],
)
def test_ajuste_al_reves_de_un_aprobado_da_los_movimientos_al_reves_y_pendiente(
    ajuste: Ajuste, esperado: Ajuste
) -> None:
    # Act
    al_reves = ajuste_al_reves(ajuste)
    # Assert
    assert al_reves == esperado


@pytest.mark.parametrize("estado", [PENDIENTE, RECHAZADO])
def test_ajuste_al_reves_de_uno_que_no_esta_aprobado_lanza_error(estado: EstadoDelAjuste) -> None:
    # Arrange: solo el aprobado cambió el vigente (decisión 116)
    ajuste = _ajuste(AUMENTO, (NUBE_TI, 3, "250.00"), estado=estado)
    # Act / Assert
    with pytest.raises(ValueError, match="Solo se anula un ajuste aprobado"):
        ajuste_al_reves(ajuste)


ORIGINAL = {(NUBE_TI, 3): D("1000.00"), (NUBE_TI, 4): D("1000.00"), (NUBE_VENTAS, 3): D("500.00")}


def test_calcular_vigente_sin_ajustes_es_el_original() -> None:
    # Act
    vigente = calcular_vigente(ORIGINAL, [])
    # Assert
    assert vigente == ORIGINAL


def test_calcular_vigente_suma_los_movimientos_de_los_aprobados() -> None:
    # Arrange
    ajustes = [
        _ajuste(TRASLADO, (NUBE_TI, 3, "-300.00"), (NUBE_VENTAS, 3, "300.00"), estado=APROBADO),
        _ajuste(AUMENTO, (NUBE_TI, 3, "50.00"), estado=APROBADO),
    ]
    # Act
    vigente = calcular_vigente(ORIGINAL, ajustes)
    # Assert
    assert vigente == {
        (NUBE_TI, 3): D("750.00"), (NUBE_TI, 4): D("1000.00"), (NUBE_VENTAS, 3): D("800.00"),
    }


@pytest.mark.parametrize("estado", [PENDIENTE, RECHAZADO])
def test_calcular_vigente_no_cuenta_los_pendientes_ni_los_rechazados(
    estado: EstadoDelAjuste,
) -> None:
    # Arrange
    ajustes = [_ajuste(AUMENTO, (NUBE_TI, 3, "50.00"), estado=estado)]
    # Act
    vigente = calcular_vigente(ORIGINAL, ajustes)
    # Assert
    assert vigente == ORIGINAL


def test_calcular_vigente_una_linea_sin_original_parte_de_cero() -> None:
    # Arrange: un traslado a una línea creada por el ajuste (decisión 114)
    ajustes = [_ajuste(TRASLADO, (NUBE_TI, 4, "-200.00"), (NUEVA, 4, "200.00"), estado=APROBADO)]
    # Act
    vigente = calcular_vigente(ORIGINAL, ajustes)
    # Assert
    assert vigente == {**ORIGINAL, (NUBE_TI, 4): D("800.00"), (NUEVA, 4): D("200.00")}
