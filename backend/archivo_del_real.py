"""El archivo del real (CSV o XLSX) leído como filas para el dominio (decisión 37).

Es un adaptador del borde: sabe de formatos y de celdas, y las reglas las decide `leer_real`.
`leer_filas` lee cualquier tabla con encabezado, como la de una base (decisión 44).
"""

import csv
import io
from collections.abc import Callable, Mapping, Sequence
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
    """Las filas del archivo del real y sus errores; lanza ValueError si no se lee entero."""
    filas, errores = leer_filas(nombre, contenido, OBLIGATORIAS, _fila, (OPCIONAL,))
    return ArchivoLeido(filas, errores)


def leer_filas[T](
    nombre: str, contenido: bytes, obligatorias: Sequence[str],
    leer_fila: Callable[[int, Celdas], T], opcionales: Sequence[str] = (),
) -> tuple[tuple[T, ...], tuple[ErrorDeFila, ...]]:
    """La fila 1 es el encabezado, y cada fila lleva el número que tiene en el archivo.

    Lanza ValueError si no se puede leer el archivo entero; el ValueError de `leer_fila`
    es error de su fila, y se sigue con las demás para mostrar todos (decisión 40).
    """
    encabezado, *filas = _tabla(nombre, contenido)
    columnas = _columnas(encabezado, obligatorias, opcionales)
    leidas: list[T] = []
    errores: list[ErrorDeFila] = []
    for numero, valores in enumerate(filas, start=2):
        if all(texto_de_la_celda(valor) == "" for valor in valores):
            continue
        celdas = {columna: _celda(valores, i) for columna, i in columnas.items()}
        try:
            leidas.append(leer_fila(numero, celdas))
        except ValueError as error:
            errores.append(ErrorDeFila(numero, str(error)))
    return tuple(leidas), tuple(errores)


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
        mensaje = "No se pudo leer el archivo CSV"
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


def _columnas(
    encabezado: tuple[Celda, ...], obligatorias: Sequence[str], opcionales: Sequence[str]
) -> dict[str, int]:
    indices = {texto_de_la_celda(nombre).lower(): i for i, nombre in enumerate(encabezado)}
    faltan = [columna for columna in obligatorias if columna not in indices]
    if faltan:
        raise ValueError(f"Al archivo le faltan las columnas: {', '.join(faltan)}")
    todas = (*obligatorias, *opcionales)
    return {columna: indices[columna] for columna in todas if columna in indices}


def _fila(numero: int, celdas: Celdas) -> FilaDelArchivo:
    comprobante = texto_de(celdas, "comprobante", obligatorio=True)
    descripcion = texto_de(celdas, "descripcion", obligatorio=True)
    cuenta = texto_de(celdas, "cuenta", obligatorio=True)
    real = FilaDelReal(
        numero=numero,
        fecha=_fecha(celdas["fecha"]),
        cuenta=cuenta,
        centro=texto_de(celdas, "centro_costo") or None,  # vacío en una contrapartida
        debe=_monto(celdas["debe"], "debe"),
        haber=_monto(celdas["haber"], "haber"),
    )
    linea = texto_de(celdas, OPCIONAL) or None
    return FilaDelArchivo(real, comprobante, descripcion, linea)


def texto_de(
    celdas: Celdas, columna: str, obligatorio: bool = False,
    textos: Mapping[str, tuple[str, int]] = TEXTOS,
) -> str:
    """El texto de la columna; `textos` dice cómo se nombra en el mensaje y su largo en la base."""
    nombre, largo = textos[columna]
    texto = texto_de_la_celda(celdas.get(columna))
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
    texto = texto_de_la_celda(valor)
    if not texto:
        raise ValueError("Falta la fecha")
    for formato in FORMATOS_DE_FECHA:
        try:
            return datetime.strptime(texto, formato).date()
        except ValueError:
            continue
    raise ValueError(f"La fecha «{texto}» no se entiende: va como AAAA-MM-DD o DD/MM/AAAA")


def _monto(valor: Celda, columna: str) -> Decimal:
    """Un monto vacío vale cero (decisión 75)."""
    try:
        monto = numero_de_la_celda(valor)
    except ValueError as error:
        raise ValueError(f"El {columna} «{error}» no es un monto") from error
    return Decimal("0") if monto is None else monto


def numero_de_la_celda(valor: Celda) -> Decimal | None:
    """None si está vacía; con punto decimal, y las comas de miles se quitan.

    Lanza ValueError con el texto de la celda si no es un número.
    """
    if type(valor) in (int, float):  # Excel guarda los números como números
        return Decimal(str(valor))
    texto = texto_de_la_celda(valor)
    if not texto:
        return None
    try:
        numero = Decimal(texto.replace(",", ""))
    except InvalidOperation:
        numero = None
    if numero is None or not numero.is_finite():
        raise ValueError(texto)
    return numero


def texto_de_la_celda(valor: Celda) -> str:
    if valor is None:
        return ""
    if isinstance(valor, float) and valor.is_integer():  # una cuenta que Excel guardó como número
        return str(int(valor))
    return str(valor).strip()


def _celda(valores: tuple[Celda, ...], indice: int) -> Celda:
    return valores[indice] if indice < len(valores) else None
