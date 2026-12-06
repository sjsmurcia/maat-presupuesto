"""Qué versión de una regla o de una base vale en cada mes (decisiones 79, 84 y 124)."""

from dataclasses import dataclass

import pytest

from presupuesto.versiones import version_del_mes, versiones_por_aplicar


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


@pytest.mark.parametrize(
    ("ultimo_mes_cerrado", "esperadas"),
    [
        (0, (ENERO, JULIO, SEPTIEMBRE)),
        (3, (ENERO, JULIO, SEPTIEMBRE)),  # la de enero todavía vale de abril a junio
        (6, (JULIO, SEPTIEMBRE)),
        (7, (JULIO, SEPTIEMBRE)),  # la de julio todavía vale en agosto
        (9, (SEPTIEMBRE,)),
        (11, (SEPTIEMBRE,)),
    ],
)
def test_versiones_por_aplicar_deja_la_del_primer_mes_abierto_y_las_siguientes(
    ultimo_mes_cerrado: int, esperadas: tuple[Version, ...]
) -> None:
    # Act
    versiones = versiones_por_aplicar([ENERO, JULIO, SEPTIEMBRE], ultimo_mes_cerrado)
    # Assert: la de enero sigue vigente, pero en julio ya no se aplica (decisión 124)
    assert versiones == esperadas


def test_versiones_por_aplicar_con_el_ejercicio_cerrado_no_deja_ninguna() -> None:
    assert versiones_por_aplicar([ENERO, JULIO, SEPTIEMBRE], 12) == ()


def test_versiones_por_aplicar_antes_de_la_primera_las_deja_todas() -> None:
    # Act: en marzo todavía no vale ninguna
    versiones = versiones_por_aplicar([JULIO, SEPTIEMBRE], 2)
    # Assert
    assert versiones == (JULIO, SEPTIEMBRE)


def test_versiones_por_aplicar_las_devuelve_en_el_orden_en_que_llegan() -> None:
    assert versiones_por_aplicar([SEPTIEMBRE, ENERO, JULIO], 7) == (SEPTIEMBRE, JULIO)


@pytest.mark.parametrize("ultimo_mes_cerrado", [-1, 13])
def test_versiones_por_aplicar_con_un_mes_fuera_de_0_a_12_lanza_error(
    ultimo_mes_cerrado: int,
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="entre 0 y 12"):
        versiones_por_aplicar([ENERO], ultimo_mes_cerrado)
