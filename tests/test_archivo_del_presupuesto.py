"""El lector del archivo del presupuesto: CSV o XLSX con las columnas de la decisión 35."""

import io
from decimal import Decimal

import pytest
from openpyxl import Workbook

from backend.archivo_del_presupuesto import (
    COLUMNAS,
    escribir_plantilla,
    leer_archivo_del_presupuesto,
)
from presupuesto.importacion import FilaDelPresupuesto

ENCABEZADO = ",".join(COLUMNAS)
CIEN = ",".join(["100.00"] * 12)


def _csv(*filas: str, encabezado: str = ENCABEZADO) -> bytes:
    return "\n".join([encabezado, *filas]).encode("utf-8")


def test_leer_archivo_del_presupuesto_csv_da_cada_fila_con_sus_12_meses() -> None:
    # Arrange: el genérico va solo en la línea de un gasto compartido (decisión 29)
    contenido = _csv(
        f"5204,Licencias de diseño,TI,,{CIEN}",
        f"5204,Nube compartida,TI,CC-1920,{CIEN}",
    )
    # Act
    filas, errores = leer_archivo_del_presupuesto("presupuesto.csv", contenido)
    # Assert: la fila 1 es el encabezado
    cien = (Decimal("100.00"),) * 12
    assert filas == (
        FilaDelPresupuesto(2, "5204", "Licencias de diseño", "TI", None, cien),
        FilaDelPresupuesto(3, "5204", "Nube compartida", "TI", "CC-1920", cien),
    )
    assert errores == ()


def test_leer_archivo_del_presupuesto_xlsx_lee_los_numeros_de_excel() -> None:
    # Arrange: el aguinaldo cae en diciembre
    libro = Workbook()
    libro.active.append(COLUMNAS)
    libro.active.append(["5204", "Aguinaldo", "TI", None, *[0] * 11, 1250.5])
    contenido = io.BytesIO()
    libro.save(contenido)
    # Act
    filas, _ = leer_archivo_del_presupuesto("presupuesto.xlsx", contenido.getvalue())
    # Assert
    assert filas[0].montos == (*[Decimal("0")] * 11, Decimal("1250.5"))


def test_leer_archivo_del_presupuesto_un_mes_vacio_vale_cero() -> None:
    # Arrange: una línea de temporada deja meses sin monto (decisión 126)
    meses = ",".join([""] * 6 + ["100.00"] * 6)
    # Act
    filas, errores = leer_archivo_del_presupuesto(
        "presupuesto.csv", _csv(f"5204,Uniformes de verano,TI,,{meses}")
    )
    # Assert
    assert errores == ()
    assert filas[0].montos == (Decimal("0.00"),) * 6 + (Decimal("100.00"),) * 6


@pytest.mark.parametrize(
    ("fila", "mensaje"),
    [
        (f",Licencias,TI,,{CIEN}", "Falta la cuenta"),
        (f"5204,,TI,,{CIEN}", "Falta la descripción"),
        (f"5204,Licencias,,,{CIEN}", "Falta el responsable"),
        (f"5204,{'x' * 201},TI,,{CIEN}", "La descripción tiene más de 200 caracteres"),
        ("5204,Licencias,TI,," + ",".join(["diez"] + ["1"] * 11), "El monto de enero «diez»"),
        ("5204,Licencias,TI,," + ",".join(["1"] * 11 + ["1" * 13]), "más de 12 cifras"),
    ],
)
def test_leer_archivo_del_presupuesto_una_celda_que_no_se_lee_es_error_de_su_fila(
    fila: str, mensaje: str
) -> None:
    # Act
    filas, errores = leer_archivo_del_presupuesto("presupuesto.csv", _csv(fila))
    # Assert
    assert filas == ()
    assert [error.fila for error in errores] == [2]
    assert mensaje in errores[0].mensaje


def test_leer_archivo_del_presupuesto_sin_un_mes_lanza_error() -> None:
    # Arrange
    encabezado = ENCABEZADO.removesuffix(",diciembre")
    # Act / Assert
    with pytest.raises(ValueError, match="Al archivo le faltan las columnas: diciembre"):
        leer_archivo_del_presupuesto("presupuesto.csv", _csv(encabezado=encabezado))


def test_escribir_plantilla_se_lee_de_vuelta_tal_cual() -> None:
    # Arrange: una línea del año anterior, como la trae la plantilla (decisión 36)
    meses = [Decimal("50.25")] * 12
    # Act
    contenido = escribir_plantilla([["5204", "Nube", "TI", "CC-1920", *meses]])
    # Assert
    filas, errores = leer_archivo_del_presupuesto("plantilla.xlsx", contenido)
    assert filas == (FilaDelPresupuesto(2, "5204", "Nube", "TI", "CC-1920", tuple(meses)),)
    assert errores == ()
