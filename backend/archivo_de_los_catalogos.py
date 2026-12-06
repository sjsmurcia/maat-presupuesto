"""Las plantillas de áreas y de centros, y sus archivos leídos como filas (decisiones 39 y 49).

Usa el mismo lector de CSV y XLSX que el real; si una fila puede entrar lo decide el dominio.
"""

import io
from collections.abc import Sequence

from openpyxl import Workbook

from backend.archivo_del_real import Celdas, leer_filas, texto_de
from presupuesto.catalogos import FilaDeArea, FilaDeCentro
from presupuesto.real import ErrorDeFila

COLUMNAS_DE_AREAS = ("codigo", "nombre", "superior")
COLUMNAS_DE_CENTROS = ("codigo", "nombre", "superior", "tipo", "area")
# Cómo se nombra cada columna en un mensaje, y su largo en la base.
TEXTOS = {
    "codigo": ("el código", 30),
    "nombre": ("el nombre", 200),
    "superior": ("el superior", 30),
    "tipo": ("el tipo", 15),
    "area": ("el área", 30),
}


def plantilla(columnas: Sequence[str]) -> bytes:
    """Un XLSX con solo el encabezado: así Excel en español no tiene que adivinar el separador."""
    libro = Workbook()
    libro.active.append(list(columnas))
    salida = io.BytesIO()
    libro.save(salida)
    return salida.getvalue()


def leer_areas(
    nombre: str, contenido: bytes
) -> tuple[tuple[FilaDeArea, ...], tuple[ErrorDeFila, ...]]:
    """Las filas de áreas y sus errores; lanza ValueError si no se lee entero."""
    return leer_filas(nombre, contenido, COLUMNAS_DE_AREAS, _fila_de_area)


def leer_centros(
    nombre: str, contenido: bytes
) -> tuple[tuple[FilaDeCentro, ...], tuple[ErrorDeFila, ...]]:
    """Las filas de centros y sus errores; lanza ValueError si no se lee entero."""
    return leer_filas(nombre, contenido, COLUMNAS_DE_CENTROS, _fila_de_centro)


def _fila_de_area(numero: int, celdas: Celdas) -> FilaDeArea:
    codigo, nombre = _texto(celdas, "codigo", True), _texto(celdas, "nombre", True)
    return FilaDeArea(numero, codigo, nombre, _texto(celdas, "superior") or None)


def _fila_de_centro(numero: int, celdas: Celdas) -> FilaDeCentro:
    codigo, nombre = _texto(celdas, "codigo", True), _texto(celdas, "nombre", True)
    superior = _texto(celdas, "superior") or None
    tipo, area = _texto(celdas, "tipo", True), _texto(celdas, "area", True)
    return FilaDeCentro(numero, codigo, nombre, superior, tipo, area)


def _texto(celdas: Celdas, columna: str, obligatorio: bool = False) -> str:
    return texto_de(celdas, columna, obligatorio, TEXTOS)
