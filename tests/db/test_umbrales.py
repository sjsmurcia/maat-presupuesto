"""Los umbrales de la lectura, guardados en cada empresa (decisiones 47 y 104)."""

from decimal import Decimal

import pytest
from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A

CAMBIAR_UMBRALES = (
    "UPDATE empresas SET umbral_superior = :superior, umbral_inferior = :inferior WHERE id = :e"
)


def _umbrales(conexion: Connection) -> tuple[Decimal, Decimal]:
    fila = conexion.execute(
        text("SELECT umbral_superior, umbral_inferior FROM empresas WHERE id = :e"),
        {"e": EMPRESA_A},
    ).one()
    return fila.umbral_superior, fila.umbral_inferior


def test_umbrales_de_una_empresa_nueva_son_100_y_90(conexion: Connection) -> None:
    # Act: la siembra crea la empresa sin decir sus umbrales
    umbrales = _umbrales(conexion)
    # Assert
    assert umbrales == (Decimal(100), Decimal(90))


@pytest.mark.parametrize(
    ("superior", "inferior"),
    [("100", "100"), ("100", "0"), ("110.5", "92.25")],
)
def test_umbrales_con_el_inferior_entre_cero_y_el_superior_se_guardan(
    conexion: Connection, superior: str, inferior: str
) -> None:
    # Act
    conexion.execute(
        text(CAMBIAR_UMBRALES), {"e": EMPRESA_A, "superior": superior, "inferior": inferior}
    )
    # Assert
    assert _umbrales(conexion) == (Decimal(superior), Decimal(inferior))


@pytest.mark.parametrize(
    ("superior", "inferior", "error"),
    [
        ("90", "100", "ck_empresas_umbrales"),
        ("100", "-1", "ck_empresas_umbrales"),
        (None, "90", "umbral_superior"),
        ("100", None, "umbral_inferior"),
    ],
)
def test_umbrales_fuera_de_orden_o_vacios_lanzan_error(
    conexion: Connection, superior: str | None, inferior: str | None, error: str
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match=error):
        conexion.execute(
            text(CAMBIAR_UMBRALES), {"e": EMPRESA_A, "superior": superior, "inferior": inferior}
        )
