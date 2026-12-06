"""Las filas de las plantillas de los catálogos, revisadas contra lo que ya existe (39)."""

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from typing import Protocol

from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import Naturaleza
from presupuesto.real import CuentaDelCatalogo, ErrorDeFila

_TIPOS = frozenset(tipo.value for tipo in TipoCeco)
_NATURALEZAS = frozenset(naturaleza.value for naturaleza in Naturaleza)


@dataclass(frozen=True)
class FilaDeArea:
    numero: int  # la fila del archivo, para que el error diga dónde está
    codigo: str
    nombre: str
    superior: str | None  # el código del área superior (decisiones 25 y 49)


@dataclass(frozen=True)
class FilaDeCentro:
    numero: int
    codigo: str
    nombre: str
    superior: str | None  # el código del centro superior (decisión 8)
    tipo: str
    area: str  # el código de su área (decisiones 26 y 49)


@dataclass(frozen=True)
class FilaDeCuenta:
    numero: int
    codigo: str
    nombre: str
    superior: str | None  # el código de su cuenta superior
    naturaleza: str
    es_detalle: bool


@dataclass(frozen=True)
class AreaDelCatalogo:
    nombre: str
    superior: str | None  # el código de su área superior
    esta_activa: bool


@dataclass(frozen=True)
class CentroDelCatalogo:
    superior: str | None  # el código de su centro superior
    area: str  # el código de su área
    esta_activo: bool


@dataclass(frozen=True)
class _Palabras:
    """Cómo nombran los mensajes a lo de un catálogo, con su género."""

    sujeto: str
    repetido: str
    inactivo: str


_AREA = _Palabras("El área", "repetida", "inactiva")
_CENTRO = _Palabras("El centro", "repetido", "inactivo")
_CUENTA = _Palabras("La cuenta", "repetida", "inactiva")


class _FilaDelArbol(Protocol):
    @property
    def numero(self) -> int: ...
    @property
    def codigo(self) -> str: ...
    @property
    def superior(self) -> str | None: ...


@dataclass(frozen=True)
class _Arbol:
    existentes: frozenset[str]  # activos o no: el código sigue ocupado
    activos: frozenset[str]  # los que pueden recibir algo nuevo
    del_archivo: Mapping[str, str | None]  # el superior de cada código nuevo del archivo
    palabras: _Palabras


@dataclass(frozen=True)
class _CuentaSuperior:
    naturaleza: str
    es_detalle: bool


def buscar_errores_de_areas(
    filas: Sequence[FilaDeArea], existentes: Mapping[str, AreaDelCatalogo]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra las áreas que ya existen, por código.

    Un área inactiva sigue ocupando su código y su nombre, pero no recibe sub-áreas (120).
    """
    activas = frozenset(codigo for codigo, area in existentes.items() if area.esta_activa)
    arbol = _arbol(filas, existentes, activas, _AREA)
    nombres = frozenset(area.nombre for area in existentes.values())
    return _juntar(filas, _errores_del_arbol(filas, arbol), _errores_de_los_nombres(filas, nombres))


def buscar_errores_de_centros(
    filas: Sequence[FilaDeCentro],
    existentes: Mapping[str, CentroDelCatalogo],
    areas: Mapping[str, AreaDelCatalogo],
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra los centros y las áreas, por código.

    Un centro inactivo sigue ocupando su código; lo inactivo no recibe centros nuevos (120).
    """
    arbol = _arbol(filas, existentes, _centros_activos(existentes), _CENTRO)
    propios = [_error_del_centro(fila, areas) for fila in filas]
    return _juntar(filas, _errores_del_arbol(filas, arbol), propios)


def buscar_errores_de_cuentas(
    filas: Sequence[FilaDeCuenta], existentes: Mapping[str, CuentaDelCatalogo]
) -> tuple[ErrorDeFila, ...]:
    """Un error por fila, en el orden de las filas, contra las cuentas que ya existen, por código.

    Su superior, del archivo o de las que ya existen, es de grupo, de su naturaleza (122) y
    activo: lo inactivo no recibe cuentas nuevas, aunque su código siga ocupado (120).
    """
    activas = frozenset(codigo for codigo, cuenta in existentes.items() if cuenta.esta_activa)
    arbol = _arbol(filas, existentes, activas, _CUENTA)
    propias = [_error_de_la_naturaleza(fila) for fila in filas]
    superiores = _cuentas_superiores(filas, existentes)
    del_superior = [_error_de_la_cuenta_superior(fila, superiores) for fila in filas]
    return _juntar(filas, _errores_del_arbol(filas, arbol), propias, del_superior)


def _arbol(
    filas: Sequence[_FilaDelArbol], existentes: Mapping[str, object], activos: frozenset[str],
    palabras: _Palabras,
) -> _Arbol:
    """Lo que ya existe más lo nuevo del archivo; de un código repetido vale la primera fila."""
    del_archivo: dict[str, str | None] = {}
    for fila in filas:
        if fila.codigo not in existentes:
            del_archivo.setdefault(fila.codigo, fila.superior)
    return _Arbol(frozenset(existentes), activos, del_archivo, palabras)


def _juntar(
    filas: Sequence[_FilaDelArbol], *por_regla: Sequence[str | None]
) -> tuple[ErrorDeFila, ...]:
    """El primer error de cada fila, en el orden en que llegan las reglas."""
    errores: list[ErrorDeFila] = []
    for fila, *mensajes in zip(filas, *por_regla, strict=True):
        primero = next((mensaje for mensaje in mensajes if mensaje is not None), None)
        if primero is not None:
            errores.append(ErrorDeFila(fila.numero, primero))
    return tuple(errores)


def _errores_del_arbol(filas: Sequence[_FilaDelArbol], arbol: _Arbol) -> list[str | None]:
    vistos: set[str] = set()
    mensajes: list[str | None] = []
    for fila in filas:
        mensajes.append(_error_en_el_arbol(fila, arbol, vistos))
        vistos.add(fila.codigo)
    return mensajes


def _error_en_el_arbol(fila: _FilaDelArbol, arbol: _Arbol, vistos: set[str]) -> str | None:
    sujeto = arbol.palabras.sujeto
    if fila.codigo in vistos:
        return f"{sujeto} {fila.codigo} está {arbol.palabras.repetido} en el archivo"
    if fila.codigo in arbol.existentes:
        return f"{sujeto} {fila.codigo} ya existe"
    del_superior = _error_del_superior(fila.superior, arbol)
    if del_superior is not None:
        return del_superior
    if esta_en_un_ciclo(fila.codigo, arbol.del_archivo):
        return f"{sujeto} {fila.codigo} forma un ciclo con sus superiores"
    return None


def _error_del_superior(superior: str | None, arbol: _Arbol) -> str | None:
    if superior is None or superior in arbol.del_archivo or superior in arbol.activos:
        return None
    if superior in arbol.existentes:
        return f"{arbol.palabras.sujeto} superior {superior} está {arbol.palabras.inactivo}"
    return f"{arbol.palabras.sujeto} superior {superior} no existe"


def esta_en_un_ciclo(codigo: str, superiores: Mapping[str, str | None]) -> bool:
    """Sube por los superiores hasta la raíz; si vuelve a `codigo`, está en un ciclo."""
    vistos: set[str] = set()
    actual = superiores.get(codigo)
    while actual is not None and actual not in vistos:
        if actual == codigo:
            return True
        vistos.add(actual)
        actual = superiores.get(actual)
    return False


def _errores_de_los_nombres(
    filas: Sequence[FilaDeArea], de_otras: frozenset[str]
) -> list[str | None]:
    """Dos áreas con el mismo nombre no se distinguen; la base tampoco las deja."""
    vistos: set[str] = set()
    mensajes: list[str | None] = []
    for fila in filas:
        if fila.nombre in vistos:
            mensajes.append(f"El nombre «{fila.nombre}» está repetido en el archivo")
        elif fila.nombre in de_otras:
            mensajes.append(f"El nombre «{fila.nombre}» ya es de otra área")
        else:
            mensajes.append(None)
        vistos.add(fila.nombre)
    return mensajes


def _error_del_centro(fila: FilaDeCentro, areas: Mapping[str, AreaDelCatalogo]) -> str | None:
    if fila.tipo not in _TIPOS:
        return f"El tipo «{fila.tipo}» no existe: va {', '.join(sorted(_TIPOS))}"
    return error_del_area(fila.area, areas)


def error_del_centro_superior(
    superior: str, centros: Mapping[str, CentroDelCatalogo]
) -> str | None:
    """Un centro va bajo uno que existe y está activo (decisiones 8 y 120)."""
    arbol = _Arbol(frozenset(centros), _centros_activos(centros), {}, _CENTRO)
    return _error_del_superior(superior, arbol)


def _centros_activos(centros: Mapping[str, CentroDelCatalogo]) -> frozenset[str]:
    return frozenset(codigo for codigo, centro in centros.items() if centro.esta_activo)


def error_del_area(codigo: str, areas: Mapping[str, AreaDelCatalogo]) -> str | None:
    """Un centro va en un área que existe y está activa (decisiones 26 y 120)."""
    area = areas.get(codigo)
    if area is None:
        return f"El área {codigo} no existe"
    if not area.esta_activa:
        return f"El área {codigo} está inactiva"
    return None


def _error_de_la_naturaleza(fila: FilaDeCuenta) -> str | None:
    if fila.naturaleza in _NATURALEZAS:
        return None
    return f"La naturaleza «{fila.naturaleza}» no existe: va {', '.join(sorted(_NATURALEZAS))}"


def _cuentas_superiores(
    filas: Sequence[FilaDeCuenta], existentes: Mapping[str, CuentaDelCatalogo]
) -> dict[str, _CuentaSuperior]:
    """Las que ya existen y las nuevas del archivo; una fila no pisa a la que ya existe."""
    superiores = {
        codigo: _CuentaSuperior(cuenta.naturaleza.value, cuenta.es_detalle)
        for codigo, cuenta in existentes.items()
    }
    for fila in filas:
        superiores.setdefault(fila.codigo, _CuentaSuperior(fila.naturaleza, fila.es_detalle))
    return superiores


def _error_de_la_cuenta_superior(
    fila: FilaDeCuenta, superiores: Mapping[str, _CuentaSuperior]
) -> str | None:
    """Una de detalle no lleva cuentas debajo, y los totales no mezclan naturalezas (122)."""
    superior = superiores.get(fila.superior) if fila.superior is not None else None
    if superior is None:
        return None
    if superior.es_detalle:
        return f"La cuenta superior {fila.superior} es de detalle: no lleva cuentas debajo"
    if superior.naturaleza != fila.naturaleza:
        return (
            f"La cuenta superior {fila.superior} es de {superior.naturaleza}, "
            f"no de {fila.naturaleza}"
        )
    return None
