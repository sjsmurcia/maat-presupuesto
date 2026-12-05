"""El archivo de una base, con la plantilla `destino, valor`, leído como filas (decisión 44).

Usa el mismo lector de CSV y XLSX que el archivo del real; si un destino recibe lo decide la API.
"""

from dataclasses import dataclass
from decimal import Decimal

from backend.archivo_del_real import Celdas, leer_filas, numero_de_la_celda, texto_de_la_celda
from presupuesto.real import ErrorDeFila

COLUMNAS = ("destino", "valor")


@dataclass(frozen=True)
class FilaDeLaBase:
    numero: int
    destino: str
    valor: Decimal


def leer_base(
    nombre: str, contenido: bytes
) -> tuple[tuple[FilaDeLaBase, ...], tuple[ErrorDeFila, ...]]:
    """Las filas de la base y sus errores; lanza ValueError si no se lee entero."""
    return leer_filas(nombre, contenido, COLUMNAS, _fila)


def _fila(numero: int, celdas: Celdas) -> FilaDeLaBase:
    destino = texto_de_la_celda(celdas["destino"])
    if not destino:
        raise ValueError("Falta el destino")
    try:
        valor = numero_de_la_celda(celdas["valor"])
    except ValueError as error:
        raise ValueError(f"El valor «{error}» no es un número") from error
    if valor is None:
        raise ValueError("Falta el valor")
    return FilaDeLaBase(numero, destino, valor)
