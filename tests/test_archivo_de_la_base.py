"""El lector del archivo de una base: la plantilla `destino, valor` (decisión 44)."""

import io
from decimal import Decimal

import pytest
from openpyxl import Workbook

from backend.archivo_de_la_base import FilaDeLaBase, leer_base
from presupuesto.real import ErrorDeFila


def test_leer_base_da_cada_destino_con_su_valor_y_su_fila() -> None:
    # Arrange: los valores llevan los decimales que necesiten (decisión 4)
    contenido = b"destino,valor\nCC-1600,12\nCC-1700,3.25\n"
    # Act
    filas, errores = leer_base("base.csv", contenido)
    # Assert: la fila 1 es el encabezado
    assert filas == (
        FilaDeLaBase(2, "CC-1600", Decimal("12")), FilaDeLaBase(3, "CC-1700", Decimal("3.25")),
    )
    assert errores == ()


def test_leer_base_xlsx_lee_los_numeros_de_excel() -> None:
    # Arrange
    libro = Workbook()
    libro.active.append(["destino", "valor"])
    libro.active.append(["CC-1600", 1250.5])
    contenido = io.BytesIO()
    libro.save(contenido)
    # Act
    filas, _ = leer_base("base.xlsx", contenido.getvalue())
    # Assert
    assert filas == (FilaDeLaBase(2, "CC-1600", Decimal("1250.5")),)


@pytest.mark.parametrize(
    ("fila", "mensaje"),
    [
        (",12", "Falta el destino"),
        ("CC-1600,", "Falta el valor"),
        ("CC-1600,doce", "El valor «doce» no es un número"),
    ],
)
def test_leer_base_una_celda_que_no_se_lee_es_error_de_su_fila(fila: str, mensaje: str) -> None:
    # Act
    filas, errores = leer_base("base.csv", f"destino,valor\n{fila}\n".encode())
    # Assert
    assert (filas, errores) == ((), (ErrorDeFila(2, mensaje),))


def test_leer_base_sin_la_columna_valor_lanza_error() -> None:
    # Act / Assert
    with pytest.raises(ValueError, match="Al archivo le faltan las columnas: valor"):
        leer_base("base.csv", b"destino\nCC-1600\n")
