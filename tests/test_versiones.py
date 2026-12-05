"""Qué versión de una regla o de una base vale en cada mes (decisiones 79 y 84)."""

from dataclasses import dataclass

import pytest

from presupuesto.versiones import version_del_mes


@dataclass(frozen=True)
class Version:
    mes_desde: int
    nombre: str


ENERO = Version(1, "desde enero")
JULIO = Version(7, "desde julio")
SEPTIEMBRE = Version(9, "desde septiembre")


@pytest.mark.parametrize("mes", [1, 6, 12])
def test_version_del_mes_con_una_sola_desde_enero_vale_todo_el_anio(mes: int) -> None:
    # Arrange
    versiones = [ENERO]
    # Act
    version = version_del_mes(versiones, mes)
    # Assert
    assert version == ENERO


@pytest.mark.parametrize(
    ("mes", "esperada"),
    [(6, ENERO), (7, JULIO), (8, JULIO), (9, SEPTIEMBRE), (12, SEPTIEMBRE)],
)
def test_version_del_mes_con_varias_cada_una_vale_hasta_la_siguiente(
    mes: int, esperada: Version
) -> None:
    # Arrange: la de julio no tocó la de septiembre (decisión 84)
    versiones = [ENERO, JULIO, SEPTIEMBRE]
    # Act
    version = version_del_mes(versiones, mes)
    # Assert
    assert version == esperada


def test_version_del_mes_con_las_versiones_desordenadas_elige_la_misma() -> None:
    # Arrange: la base no promete ningún orden
    versiones = [SEPTIEMBRE, JULIO, ENERO]
    # Act
    version = version_del_mes(versiones, 8)
    # Assert
    assert version == JULIO


@pytest.mark.parametrize("mes", [1, 6])
def test_version_del_mes_antes_de_la_primera_devuelve_none(mes: int) -> None:
    # Arrange: la regla empieza en julio; antes, el gasto queda en el genérico (decisión 12)
    versiones = [JULIO, SEPTIEMBRE]
    # Act
    version = version_del_mes(versiones, mes)
    # Assert
    assert version is None


def test_version_del_mes_sin_versiones_devuelve_none() -> None:
    # Act
    version = version_del_mes([], 5)
    # Assert
    assert version is None


@pytest.mark.parametrize("mes", [0, 13])
def test_version_del_mes_con_un_mes_fuera_de_1_a_12_lanza_error(mes: int) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="entre 1 y 12"):
        version_del_mes([ENERO], mes)
