"""El archivo del presupuesto (CSV o XLSX) y su plantilla, con las columnas de la decisión 35.

Es un adaptador del borde: lee y escribe celdas, y qué fila entra lo decide `leer_presupuesto`.
"""

import io
from collections.abc import Sequence
from decimal import Decimal
from functools import partial

from openpyxl import Workbook

from backend.archivo_del_real import Celda, Celdas, leer_filas, numero_de_la_celda, texto_de
from presupuesto.importacion import FilaDelPresupuesto
from presupuesto.real import ErrorDeFila

MESES_DEL_ARCHIVO = (
    "enero", "febrero", "marzo", "abril", "mayo", "junio",
    "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre",
)
COLUMNAS = ("cuenta", "descripcion", "responsable", "generico", *MESES_DEL_ARCHIVO)
# Cómo se nombra cada texto en un mensaje, y su largo en la base.
TEXTOS = {
    "cuenta": ("la cuenta", 30),
    "descripcion": ("la descripción", 200),
    "responsable": ("el responsable", 30),
    "generico": ("el genérico", 30),
}
TOPE = Decimal(10) ** 12  # un monto de la base lleva 14 cifras, 2 de ellas decimales

_texto = partial(texto_de, textos=TEXTOS)


def leer_archivo_del_presupuesto(
    nombre: str, contenido: bytes
) -> tuple[tuple[FilaDelPresupuesto, ...], tuple[ErrorDeFila, ...]]:
    """Las filas del archivo y sus errores; lanza ValueError si no se lee entero."""
    return leer_filas(nombre, contenido, COLUMNAS, _fila)


def escribir_plantilla(filas: Sequence[Sequence[Celda]]) -> bytes:
    """La plantilla en XLSX: el encabezado y las filas que trae llenas (decisión 36)."""
    libro = Workbook()
    hoja = libro.active
    hoja.append(COLUMNAS)
    for fila in filas:
        hoja.append(list(fila))
    contenido = io.BytesIO()
    libro.save(contenido)
    return contenido.getvalue()


def _fila(numero: int, celdas: Celdas) -> FilaDelPresupuesto:
    return FilaDelPresupuesto(
        numero=numero,
        cuenta=_texto(celdas, "cuenta", obligatorio=True),
        descripcion=_texto(celdas, "descripcion", obligatorio=True),
        responsable=_texto(celdas, "responsable", obligatorio=True),
        generico=_texto(celdas, "generico") or None,  # solo en un gasto compartido (29)
        montos=tuple(_monto(celdas[mes], mes) for mes in MESES_DEL_ARCHIVO),
    )


def _monto(valor: Celda, mes: str) -> Decimal:
    try:
        monto = numero_de_la_celda(valor)
    except ValueError as error:
        raise ValueError(f"El monto de {mes} «{error}» no es un número") from error
    if monto is None:
        # Si un mes vacío vale cero no está decidido: mientras, falta el monto.
        raise ValueError(f"Falta el monto de {mes}")
    if abs(monto) >= TOPE:
        raise ValueError(f"El monto de {mes} tiene más de 12 cifras enteras")
    return monto
