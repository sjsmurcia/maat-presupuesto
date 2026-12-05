"""El lector del archivo del real: CSV o XLSX con las columnas de la decisión 37."""

import io
from datetime import date, datetime
from decimal import Decimal

import pytest
from openpyxl import Workbook

from backend.archivo_del_real import ArchivoLeido, FilaDelArchivo, leer_archivo
from presupuesto.real import ErrorDeFila, FilaDelReal

ENCABEZADO = "comprobante,fecha,descripcion,cuenta,centro_costo,debe,haber"


def _csv(*filas: str, encabezado: str = ENCABEZADO) -> bytes:
    return "\n".join([encabezado, *filas]).encode("utf-8")


def _xlsx(*filas: tuple[object, ...]) -> bytes:
    libro = Workbook()
    hoja = libro.active
    hoja.append(ENCABEZADO.split(","))
    for fila in filas:
        hoja.append(list(fila))
    contenido = io.BytesIO()
    libro.save(contenido)
    return contenido.getvalue()


def test_leer_archivo_csv_da_cada_fila_con_su_numero_del_archivo() -> None:
    # Arrange: el pago de la luz y su contrapartida en bancos, sin centro
    contenido = _csv(
        "P-001,2027-03-10,Pago de la luz,5201,CC-1910,1000.00,0.00",
        "P-001,2027-03-10,Pago de la luz,1101,,0.00,1000.00",
    )
    # Act
    archivo = leer_archivo("real.csv", contenido)
    # Assert: la fila 1 es el encabezado
    assert archivo == ArchivoLeido(
        filas=(
            FilaDelArchivo(
                FilaDelReal(2, date(2027, 3, 10), "5201", "CC-1910", Decimal("1000.00"),
                            Decimal("0.00")),
                "P-001", "Pago de la luz", None,
            ),
            FilaDelArchivo(
                FilaDelReal(3, date(2027, 3, 10), "1101", None, Decimal("0.00"),
                            Decimal("1000.00")),
                "P-001", "Pago de la luz", None,
            ),
        ),
        errores=(),
    )


def test_leer_archivo_csv_con_punto_y_coma_bom_y_descripcion_de_linea() -> None:
    # Arrange: como lo guarda Excel en español
    contenido = (
        "﻿comprobante;fecha;descripcion;cuenta;centro_costo;debe;haber;descripcion_linea\n"
        "P-002;15/03/2027;Vigilancia;5202;CC-1910;1,250.50;;Turno de noche\n"
    ).encode("utf-8")
    # Act
    fila = leer_archivo("real.csv", contenido).filas[0]
    # Assert: DD/MM/AAAA, comas de miles y un haber vacío, que vale cero
    assert (fila.real.fecha, fila.real.debe, fila.real.haber) == (
        date(2027, 3, 15), Decimal("1250.50"), Decimal("0"),
    )
    assert fila.descripcion_linea == "Turno de noche"


def test_leer_archivo_csv_en_windows_1252_lee_las_tildes_y_la_enie() -> None:
    # Arrange: como lo guarda Excel en Windows si no se elige UTF-8 (decisión 76)
    contenido = _csv("P-001,2027-03-10,Peña y Tecnología,5201,CC-1910,10.00,0.00")
    contenido = contenido.decode("utf-8").encode("cp1252")
    # Act
    fila = leer_archivo("real.csv", contenido).filas[0]
    # Assert
    assert fila.descripcion == "Peña y Tecnología"


def test_leer_archivo_csv_con_fin_de_linea_de_mac_da_las_mismas_filas() -> None:
    # Arrange: el «CSV (Macintosh)» de Excel termina cada línea solo en \r
    lineas = (
        ENCABEZADO,
        "P-001,2027-03-10,Pago de la luz,5201,CC-1910,1000.00,0.00",
        "P-001,2027-03-10,Pago de la luz,1101,,0.00,1000.00",
    )
    # Act
    de_mac = leer_archivo("real.csv", "".join(f"{linea}\r" for linea in lineas).encode())
    de_windows = leer_archivo("real.csv", "".join(f"{linea}\r\n" for linea in lineas).encode())
    # Assert
    assert de_mac == de_windows
    assert [fila.real.numero for fila in de_mac.filas] == [2, 3]


def test_leer_archivo_csv_de_mac_elige_el_separador_por_el_encabezado() -> None:
    # Arrange: punto y coma, y en todo el archivo hay más comas que puntos y comas
    descripcion = ", ".join(f"servicio {numero}" for numero in range(1, 15))
    lineas = (ENCABEZADO.replace(",", ";"), f"P-001;2027-03-10;{descripcion};5201;CC-1910;10.00;0")
    # Act
    fila = leer_archivo("real.csv", "".join(f"{linea}\r" for linea in lineas).encode()).filas[0]
    # Assert
    assert fila.descripcion == descripcion


@pytest.mark.parametrize(
    ("debe", "haber", "esperado"),
    [("", "1000.00", ("0", "1000.00")), ("1000.00", "", ("1000.00", "0")), ("", "", ("0", "0"))],
)
def test_leer_archivo_un_debe_o_un_haber_vacio_vale_cero(
    debe: str, haber: str, esperado: tuple[str, str]
) -> None:
    # Arrange: cada línea de la contabilidad trae solo uno de los dos (decisión 75)
    contenido = _csv(f"P-001,2027-03-10,Pago,5201,CC-1910,{debe},{haber}")
    # Act
    fila = leer_archivo("real.csv", contenido).filas[0]
    # Assert
    assert (fila.real.debe, fila.real.haber) == (Decimal(esperado[0]), Decimal(esperado[1]))


def test_leer_archivo_xlsx_lee_fechas_y_numeros_de_excel() -> None:
    # Arrange: Excel guarda la fecha como fecha y la cuenta y los montos como números
    contenido = _xlsx(("P-003", datetime(2027, 3, 20), "Alquiler", 5203, "CC-1000", 4500.75, 0))
    # Act
    fila = leer_archivo("real.xlsx", contenido).filas[0]
    # Assert
    assert fila.real == FilaDelReal(
        2, date(2027, 3, 20), "5203", "CC-1000", Decimal("4500.75"), Decimal("0"),
    )


def test_leer_archivo_se_salta_las_filas_vacias_sin_cambiar_los_numeros() -> None:
    # Arrange: la fila 3 está vacía
    contenido = _csv(
        "P-001,2027-03-10,Luz,5201,CC-1910,10.00,0.00",
        ",,,,,,",
        "P-002,2027-03-11,Agua,5201,CC-1910,20.00,0.00",
    )
    # Act
    archivo = leer_archivo("real.csv", contenido)
    # Assert
    assert [fila.real.numero for fila in archivo.filas] == [2, 4]


@pytest.mark.parametrize(
    ("fila", "mensaje"),
    [
        ("P-001,10-03-2027,Luz,5201,CC-1910,10.00,0.00", "La fecha «10-03-2027» no se entiende"),
        ("P-001,,Luz,5201,CC-1910,10.00,0.00", "Falta la fecha"),
        ("P-001,2027-03-10,Luz,5201,CC-1910,diez,0.00", "El debe «diez» no es un monto"),
        ("P-001,2027-03-10,Luz,5201,CC-1910,10.00,1.2.3", "El haber «1.2.3» no es un monto"),
        (",2027-03-10,Luz,5201,CC-1910,10.00,0.00", "Falta el comprobante"),
        ("P-001,2027-03-10,,5201,CC-1910,10.00,0.00", "Falta la descripción"),
        ("P-001,2027-03-10,Luz,,CC-1910,10.00,0.00", "Falta la cuenta"),
        (f"{'P' * 31},2027-03-10,Luz,5201,CC-1910,10.00,0.00", "El comprobante tiene más de 30"),
    ],
)
def test_leer_archivo_una_celda_que_no_se_puede_leer_es_error_de_su_fila(
    fila: str, mensaje: str
) -> None:
    # Act
    archivo = leer_archivo("real.csv", _csv(fila))
    # Assert
    assert archivo.filas == ()
    assert [error.fila for error in archivo.errores] == [2]
    assert archivo.errores[0].mensaje.startswith(mensaje)


def test_leer_archivo_junta_los_errores_y_sigue_con_las_filas_buenas() -> None:
    # Arrange
    contenido = _csv(
        "P-001,2027-03-10,Luz,5201,CC-1910,diez,0.00",
        "P-002,2027-03-11,Agua,5201,CC-1910,20.00,0.00",
    )
    # Act
    archivo = leer_archivo("real.csv", contenido)
    # Assert
    assert [fila.real.numero for fila in archivo.filas] == [3]
    assert archivo.errores == (ErrorDeFila(2, "El debe «diez» no es un monto"),)


def test_leer_archivo_sin_columnas_obligatorias_lanza_error() -> None:
    # Arrange
    sin_dos = "comprobante,fecha,descripcion,cuenta,debe"
    contenido = _csv("P-001,2027-03-10,Luz,5201,10.00", encabezado=sin_dos)
    # Act / Assert
    with pytest.raises(ValueError, match="Al archivo le faltan las columnas: centro_costo, haber"):
        leer_archivo("real.csv", contenido)


@pytest.mark.parametrize(
    ("nombre", "contenido", "mensaje"),
    [
        ("real.pdf", b"%PDF", "El archivo tiene que ser CSV o XLSX"),
        # 0x81 no es un carácter ni en UTF-8 ni en Windows-1252
        ("real.csv", b"comprobante,fecha\nP-001,\x81", "en UTF-8 o en Windows-1252"),
        # El lector de CSV de Python no lee una celda de más de 128 KB (decisión 77)
        (
            "real.csv",
            _csv(f"P-001,2027-03-10,{'x' * 200_000},5201,CC-1910,10.00,0.00"),
            "Una celda del archivo pasa de 128 KB; revisa que sea el archivo del real",
        ),
        ("real.xlsx", b"no es un excel", "No se pudo abrir el archivo XLSX"),
        ("real.csv", b"", "El archivo está vacío"),
    ],
)
def test_leer_archivo_que_no_se_puede_abrir_lanza_error(
    nombre: str, contenido: bytes, mensaje: str
) -> None:
    # Act / Assert
    with pytest.raises(ValueError, match=mensaje):
        leer_archivo(nombre, contenido)
