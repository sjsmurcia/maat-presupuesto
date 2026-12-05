"""El archivo del real (CSV o XLSX) leído como filas para el dominio (decisión 37).

Es un adaptador del borde: sabe de formatos y de celdas, y las reglas las decide `leer_real`.
"""

import csv
import io
from collections.abc import Callable, Mapping
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from zipfile import BadZipFile

from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException

from presupuesto.real import ErrorDeFila, FilaDelReal

OBLIGATORIAS = ("comprobante", "fecha", "descripcion", "cuenta", "centro_costo", "debe", "haber")
OPCIONAL = "descripcion_linea"
FORMATOS_DE_FECHA = ("%Y-%m-%d", "%d/%m/%Y")
CODIFICACIONES = ("utf-8-sig", "cp1252")  # utf-8-sig quita la marca que deja Excel al inicio
# Cómo se nombra cada texto en un mensaje, y su largo en la base.
TEXTOS = {
    "comprobante": ("el comprobante", 30),
    "descripcion": ("la descripción", 200),
    "cuenta": ("la cuenta", 30),
    "centro_costo": ("el centro de costo", 30),
    OPCIONAL: ("la descripción de la línea", 200),
}

Celda = object
Celdas = Mapping[str, Celda]


@dataclass(frozen=True)
class FilaDelArchivo:
    """Una fila leída: lo que el dominio clasifica y lo que se guarda tal cual (decisión 71)."""

    real: FilaDelReal
    comprobante: str
    descripcion: str
    descripcion_linea: str | None


@dataclass(frozen=True)
class ArchivoLeido:
    filas: tuple[FilaDelArchivo, ...]
    errores: tuple[ErrorDeFila, ...]


def leer_archivo(nombre: str, contenido: bytes) -> ArchivoLeido:
    """Lanza ValueError si no se puede leer el archivo entero; una celda mala es error de su fila.

    La fila 1 es el encabezado, y cada fila lleva el número que tiene en el archivo.
    """
    encabezado, *filas = _tabla(nombre, contenido)
    columnas = _columnas(encabezado)
    leidas: list[FilaDelArchivo] = []
    errores: list[ErrorDeFila] = []
    for numero, valores in enumerate(filas, start=2):
        if all(_texto(valor) == "" for valor in valores):
            continue
        celdas = {columna: _celda(valores, i) for columna, i in columnas.items()}
        try:
            leidas.append(_fila(numero, celdas))
        except ValueError as error:
            errores.append(ErrorDeFila(numero, str(error)))
    return ArchivoLeido(tuple(leidas), tuple(errores))


def _tabla(nombre: str, contenido: bytes) -> list[tuple[Celda, ...]]:
    extension = nombre.lower().rsplit(".", 1)[-1] if "." in nombre else ""
    lector = _LECTORES.get(extension)
    if lector is None:
        raise ValueError("El archivo tiene que ser CSV o XLSX")
    filas = lector(contenido)
    if not filas:
        raise ValueError("El archivo está vacío")
    return filas


def _filas_del_csv(contenido: bytes) -> list[tuple[Celda, ...]]:
    # Con newline="" la línea termina en \n, en \r\n o solo en \r, como el CSV de Mac.
    lineas = io.StringIO(_decodificar(contenido), newline="")
    primera = lineas.readline()
    lineas.seek(0)
    # Excel en español separa con punto y coma; si no, con coma.
    separador = ";" if primera.count(";") > primera.count(",") else ","
    try:
        return [tuple(fila) for fila in csv.reader(lineas, delimiter=separador)]
    except csv.Error as error:
        # csv.Error no trae un código: el límite de la celda se reconoce por su texto.
        if "field limit" not in str(error):
            raise
        mensaje = "Una celda del archivo pasa de 128 KB; revisa que sea el archivo del real"
        raise ValueError(mensaje) from error


def _decodificar(contenido: bytes) -> str:
    """Primero UTF-8, con o sin la marca de Excel; si no se puede, Windows-1252 (decisión 76)."""
    for codificacion in CODIFICACIONES:
        try:
            return contenido.decode(codificacion)
        except UnicodeDecodeError:
            continue
    raise ValueError("El archivo CSV tiene que estar en UTF-8 o en Windows-1252")


def _filas_del_xlsx(contenido: bytes) -> list[tuple[Celda, ...]]:
    try:
        libro = load_workbook(io.BytesIO(contenido), read_only=True, data_only=True)
    except (BadZipFile, InvalidFileException, KeyError) as error:
        raise ValueError("No se pudo abrir el archivo XLSX") from error
    return [tuple(fila) for fila in libro.active.iter_rows(values_only=True)]


_LECTORES: dict[str, Callable[[bytes], list[tuple[Celda, ...]]]] = {
    "csv": _filas_del_csv,
    "xlsx": _filas_del_xlsx,
}


def _columnas(encabezado: tuple[Celda, ...]) -> dict[str, int]:
    indices = {_texto(nombre).lower(): i for i, nombre in enumerate(encabezado)}
    faltan = [columna for columna in OBLIGATORIAS if columna not in indices]
    if faltan:
        raise ValueError(f"Al archivo le faltan las columnas: {', '.join(faltan)}")
    todas = (*OBLIGATORIAS, OPCIONAL)
    return {columna: indices[columna] for columna in todas if columna in indices}


def _fila(numero: int, celdas: Celdas) -> FilaDelArchivo:
    comprobante = _texto_de(celdas, "comprobante", obligatorio=True)
    descripcion = _texto_de(celdas, "descripcion", obligatorio=True)
    cuenta = _texto_de(celdas, "cuenta", obligatorio=True)
    real = FilaDelReal(
        numero=numero,
        fecha=_fecha(celdas["fecha"]),
        cuenta=cuenta,
        centro=_texto_de(celdas, "centro_costo") or None,  # vacío en una contrapartida
        debe=_monto(celdas["debe"], "debe"),
        haber=_monto(celdas["haber"], "haber"),
    )
    linea = _texto_de(celdas, OPCIONAL) or None
    return FilaDelArchivo(real, comprobante, descripcion, linea)


def _texto_de(celdas: Celdas, columna: str, obligatorio: bool = False) -> str:
    nombre, largo = TEXTOS[columna]
    texto = _texto(celdas.get(columna))
    if obligatorio and not texto:
        raise ValueError(f"Falta {nombre}")
    if len(texto) > largo:
        raise ValueError(f"{nombre.capitalize()} tiene más de {largo} caracteres")
    return texto


def _fecha(valor: Celda) -> date:
    if isinstance(valor, datetime):  # Excel guarda las fechas como fechas
        return valor.date()
    if isinstance(valor, date):
        return valor
    texto = _texto(valor)
    if not texto:
        raise ValueError("Falta la fecha")
    for formato in FORMATOS_DE_FECHA:
        try:
            return datetime.strptime(texto, formato).date()
        except ValueError:
            continue
    raise ValueError(f"La fecha «{texto}» no se entiende: va como AAAA-MM-DD o DD/MM/AAAA")


def _monto(valor: Celda, columna: str) -> Decimal:
    """Un monto vacío vale cero; con punto decimal, y las comas de miles se quitan."""
    if type(valor) in (int, float):  # Excel guarda los montos como números
        return Decimal(str(valor))
    texto = _texto(valor)
    if not texto:
        return Decimal("0")
    try:
        monto = Decimal(texto.replace(",", ""))
    except InvalidOperation:
        monto = None
    if monto is None or not monto.is_finite():
        raise ValueError(f"El {columna} «{texto}» no es un monto")
    return monto


def _texto(valor: Celda) -> str:
    if valor is None:
        return ""
    if isinstance(valor, float) and valor.is_integer():  # una cuenta que Excel guardó como número
        return str(int(valor))
    return str(valor).strip()


def _celda(valores: tuple[Celda, ...], indice: int) -> Celda:
    return valores[indice] if indice < len(valores) else None
