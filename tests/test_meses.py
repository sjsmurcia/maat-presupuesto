from decimal import Decimal

import pytest

from presupuesto.meses import (
    OpcionDePeriodo,
    Periodo,
    periodos_de,
    repartir_en_meses,
    validar_montos,
    validar_periodos,
    validar_total,
)


def test_repartir_en_meses_un_total_que_se_divide_exacto_da_12_montos_iguales() -> None:
    # Act
    meses = repartir_en_meses(Decimal("1200.00"))
    # Assert
    assert meses == (Decimal("100.00"),) * 12


def test_repartir_en_meses_con_centavos_que_sobran_los_da_a_los_primeros_meses() -> None:
    # Act: 1000.00 / 12 = 83.333…, así que sobran 4 centavos
    meses = repartir_en_meses(Decimal("1000.00"))
    # Assert
    assert meses == (Decimal("83.34"),) * 4 + (Decimal("83.33"),) * 8


@pytest.mark.parametrize("total", ["0.00", "0.01", "0.11", "5000.00", "999999.99"])
def test_repartir_en_meses_da_12_meses_que_suman_exacto_el_total(total: str) -> None:
    # Act
    meses = repartir_en_meses(Decimal(total))
    # Assert
    assert len(meses) == 12
    assert sum(meses, Decimal(0)) == Decimal(total)


def test_repartir_en_meses_con_mas_de_dos_decimales_lanza_error() -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="mas de 2 decimales"):
        repartir_en_meses(Decimal("100.001"))


@pytest.mark.parametrize(
    ("opcion", "esperado"),
    [
        (OpcionDePeriodo.MENSUAL, tuple((mes, mes) for mes in range(1, 13))),
        (OpcionDePeriodo.BIMESTRAL, ((1, 2), (3, 4), (5, 6), (7, 8), (9, 10), (11, 12))),
        (OpcionDePeriodo.TRIMESTRAL, ((1, 3), (4, 6), (7, 9), (10, 12))),
        (OpcionDePeriodo.CUATRIMESTRAL, ((1, 4), (5, 8), (9, 12))),
        (OpcionDePeriodo.SEMESTRAL, ((1, 6), (7, 12))),
        (OpcionDePeriodo.ANUAL, ((1, 12),)),
    ],
)
def test_periodos_de_cada_opcion_rapida_da_sus_rangos_de_meses(
    opcion: OpcionDePeriodo, esperado: tuple[Periodo, ...]
) -> None:
    # Act
    periodos = periodos_de(opcion)
    # Assert
    assert periodos == esperado


@pytest.mark.parametrize("opcion", list(OpcionDePeriodo))
def test_periodos_de_cada_opcion_rapida_pasa_la_validacion(opcion: OpcionDePeriodo) -> None:
    # Act / Assert: no lanza
    validar_periodos(periodos_de(opcion))


@pytest.mark.parametrize(
    "periodos",
    [
        [(1, 12)],
        [(1, 1), (2, 6), (7, 12)],
        [(7, 12), (1, 6)],  # el orden en que llegan no importa
    ],
)
def test_validar_periodos_que_cubren_los_12_meses_sin_traslaparse_no_lanza(
    periodos: list[Periodo],
) -> None:
    # Act / Assert: no lanza
    validar_periodos(periodos)


def test_validar_periodos_sin_ninguno_lanza_error() -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="al menos un período"):
        validar_periodos([])


@pytest.mark.parametrize("periodo", [(0, 3), (5, 4), (10, 13)])
def test_validar_periodos_con_un_rango_al_reves_o_fuera_de_1_a_12_lanza_error(
    periodo: Periodo,
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="entre el mes 1 y el 12"):
        validar_periodos([periodo])


@pytest.mark.parametrize(
    "periodos",
    [
        [(1, 6), (6, 12)],
        [(1, 12), (4, 6)],
    ],
)
def test_validar_periodos_que_se_traslapan_lanza_error(periodos: list[Periodo]) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="se traslapan"):
        validar_periodos(periodos)


@pytest.mark.parametrize(
    "periodos",
    [
        [(1, 6)],
        [(1, 5), (7, 12)],
        [(2, 12)],
    ],
)
def test_validar_periodos_que_dejan_meses_sin_cubrir_lanza_error(
    periodos: list[Periodo],
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="cubrir los 12 meses"):
        validar_periodos(periodos)


def test_validar_montos_en_cero_o_positivos_no_lanza() -> None:
    # Arrange: una línea de temporada deja meses en cero (decisión 126)
    montos = (Decimal("0.00"),) * 6 + (Decimal("250.00"),) * 6
    # Act / Assert: no lanza
    validar_montos(montos)


@pytest.mark.parametrize(
    ("mes", "nombre"), [(1, "enero"), (3, "marzo"), (9, "septiembre"), (12, "diciembre")]
)
def test_validar_montos_con_un_mes_negativo_lanza_error_con_su_nombre(
    mes: int, nombre: str
) -> None:
    # Arrange: el signo lo pone la naturaleza de la cuenta (decisión 127)
    montos = [Decimal("100.00")] * 12
    montos[mes - 1] = Decimal("-0.01")
    # Act / Assert
    with pytest.raises(ValueError, match=f"El monto de {nombre} no puede ser negativo"):
        validar_montos(montos)


@pytest.mark.parametrize("total", [Decimal("0.00"), Decimal("1200.00")])
def test_validar_total_en_cero_o_positivo_no_lanza(total: Decimal) -> None:
    # Act / Assert: no lanza
    validar_total(total)


def test_validar_total_negativo_lanza_error_que_dice_el_total() -> None:
    # Act / Assert: el total no es un mes, así que el error no nombra a enero (decisión 127)
    with pytest.raises(ValueError, match="El total del año no puede ser negativo"):
        validar_total(Decimal("-0.01"))
