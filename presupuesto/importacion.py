"""Las filas del archivo del presupuesto: cuáles entran al borrador y cuáles tienen error."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from decimal import Decimal

from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import recibe_presupuesto
from presupuesto.dominio import CENTAVO
from presupuesto.lineas import validar_generico
from presupuesto.meses import validar_montos
from presupuesto.real import CuentaDelCatalogo, ErrorDeFila

# Una línea es la misma si coinciden cuenta, descripción y responsable (decisión 35).
Clave = tuple[str, str, str]


@dataclass(frozen=True)
class FilaDelPresupuesto:
    numero: int  # la fila del archivo, para que el error diga dónde está
    cuenta: str
    descripcion: str
    responsable: str  # el código del área (decisión 49)
    generico: str | None  # solo en la línea de un gasto compartido (decisión 29)
    montos: tuple[Decimal, ...]  # de enero a diciembre (decisión 56)


@dataclass(frozen=True)
class LecturaDelPresupuesto:
    lineas: tuple[FilaDelPresupuesto, ...]
    errores: tuple[ErrorDeFila, ...]


def leer_presupuesto(
    filas: Sequence[FilaDelPresupuesto],
    cuentas: Mapping[str, CuentaDelCatalogo],
    areas: Mapping[str, bool],  # código → está activa (decisión 58)
    centros: Mapping[str, TipoCeco],  # solo los activos (decisiones 74 y 86)
    existentes: frozenset[Clave],  # las líneas que ya tiene el borrador
) -> LecturaDelPresupuesto:
    """Valida cada fila contra el catálogo y el borrador, con las reglas de la captura a mano.

    Junta los errores de todas las filas: que no entre ninguna si hay alguno lo decide la API (40).
    """
    lineas: list[FilaDelPresupuesto] = []
    errores: list[ErrorDeFila] = []
    vistas: dict[Clave, int] = {}  # la primera fila del archivo con cada línea
    for fila in filas:
        resultado = _leer_fila(fila, cuentas, areas, centros)
        if isinstance(resultado, FilaDelPresupuesto):
            resultado = _sin_repetir(resultado, existentes, vistas)
        vistas.setdefault(_clave(fila), fila.numero)
        if isinstance(resultado, ErrorDeFila):
            errores.append(resultado)
        else:
            lineas.append(resultado)
    return LecturaDelPresupuesto(tuple(lineas), tuple(errores))


def _leer_fila(
    fila: FilaDelPresupuesto,
    cuentas: Mapping[str, CuentaDelCatalogo],
    areas: Mapping[str, bool],
    centros: Mapping[str, TipoCeco],
) -> FilaDelPresupuesto | ErrorDeFila:
    """La fila tal cual, o el primer error que tiene contra el catálogo."""
    cuenta = cuentas.get(fila.cuenta)
    if cuenta is None:
        return ErrorDeFila(fila.numero, f"La cuenta {fila.cuenta} no está en el catálogo")
    mensaje = (
        _buscar_error_de_la_cuenta(fila.cuenta, cuenta)
        or _buscar_error_del_area(fila.responsable, areas)
        or _buscar_error_del_generico(fila, cuenta, centros)
        or _buscar_error_de_los_montos(fila.montos)
    )
    return fila if mensaje is None else ErrorDeFila(fila.numero, mensaje)


def _buscar_error_de_la_cuenta(codigo: str, cuenta: CuentaDelCatalogo) -> str | None:
    if recibe_presupuesto(cuenta.naturaleza, cuenta.es_detalle, cuenta.esta_activa):
        return None
    return f"La cuenta {codigo} no recibe presupuesto"


def _buscar_error_del_area(responsable: str, areas: Mapping[str, bool]) -> str | None:
    if responsable not in areas:
        return f"El área {responsable} no es de esta empresa"
    if not areas[responsable]:
        return f"El área {responsable} está inactiva: ya no recibe líneas nuevas"
    return None


def _buscar_error_del_generico(
    fila: FilaDelPresupuesto, cuenta: CuentaDelCatalogo, centros: Mapping[str, TipoCeco]
) -> str | None:
    try:
        validar_generico(fila.cuenta, cuenta, fila.generico, centros)
    except ValueError as error:
        return str(error)
    return None


def _buscar_error_de_los_montos(montos: Sequence[Decimal]) -> str | None:
    if any(monto != monto.quantize(CENTAVO) for monto in montos):
        return "Los montos no pueden tener más de 2 decimales"
    try:
        validar_montos(montos)
    except ValueError as error:
        return str(error)
    return None


def _sin_repetir(
    fila: FilaDelPresupuesto, existentes: frozenset[Clave], vistas: Mapping[Clave, int]
) -> FilaDelPresupuesto | ErrorDeFila:
    """Una línea repetida es un error (decisión 35), contra el borrador o dentro del archivo."""
    clave = _clave(fila)
    linea = f"La línea {fila.cuenta} «{fila.descripcion}» de {fila.responsable}"
    if clave in existentes:
        return ErrorDeFila(fila.numero, f"{linea} ya está en el borrador")
    if clave in vistas:
        return ErrorDeFila(fila.numero, f"{linea} ya está en la fila {vistas[clave]}")
    return fila


def _clave(fila: FilaDelPresupuesto) -> Clave:
    return (fila.cuenta, fila.descripcion, fila.responsable)
