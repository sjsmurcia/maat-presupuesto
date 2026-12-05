"""Inactivar un área o un centro en vez de borrarlo (decisiones 39, 123 y 124)."""

import uuid
from collections.abc import Callable, Iterable, Iterator, Mapping, Sequence
from contextlib import contextmanager
from typing import Any

from fastapi import APIRouter
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.areas import area_a_json
from backend.catalogos_por_archivo import CatalogoEditar, areas_del_catalogo
from backend.centros import centro_a_json
from backend.centros_por_archivo import centros_del_catalogo
from backend.bases import valores_por_vigencia
from backend.db.modelos import (
    Area,
    BaseDeReparto,
    Centro,
    Ejercicio,
    FijoDeRegla,
    Linea,
    PedazoDeRegla,
    Regla,
    VigenciaDeBase,
)
from backend.errores import ErrorDeLaApi
from backend.reglas import agrupar, partes_de_las_reglas
from presupuesto.inactivacion import (
    LineaConGenerico,
    VersionDeRegla,
    validar_inactivacion_del_area,
    validar_inactivacion_del_centro,
)
from presupuesto.meses import MESES
from presupuesto.versiones import versiones_por_aplicar

rutas_de_la_inactivacion = APIRouter(prefix="/empresas/{empresa_id}")

# por ejercicio y base: el nombre de la base y los centros de sus versiones por aplicar
type _BasesPorAplicar = dict[tuple[uuid.UUID, uuid.UUID], tuple[str, frozenset[str]]]
rutas = rutas_de_la_inactivacion


@rutas.post("/areas/{area_id}/inactivar")
def inactivar_area(
    empresa_id: uuid.UUID, area_id: uuid.UUID, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Sus líneas se quedan (decisión 58); sus centros y sus sub-áreas se inactivan antes (123)."""
    area = sesion.get(Area, area_id)
    if area is None or area.empresa_id != empresa_id:
        raise ErrorDeLaApi(404, f"No existe el área {area_id}")
    areas = areas_del_catalogo(sesion, empresa_id)
    with como_conflicto():
        validar_inactivacion_del_area(area.codigo, areas, centros_del_catalogo(sesion, empresa_id))
    area.activa = False
    sesion.flush()
    return area_a_json(area)


@rutas.post("/centros/{codigo}/inactivar")
def inactivar_centro(empresa_id: uuid.UUID, codigo: str, sesion: CatalogoEditar) -> dict[str, Any]:
    """Sus sub-centros se inactivan antes, y una regla o una línea que lo usa se corrige (124)."""
    centro = sesion.get(Centro, (empresa_id, codigo))
    if centro is None:
        raise ErrorDeLaApi(404, f"No existe el centro {codigo}")
    centros = centros_del_catalogo(sesion, empresa_id)
    reglas = reglas_por_aplicar(sesion, empresa_id)
    with como_conflicto():
        validar_inactivacion_del_centro(
            codigo, centros, reglas, lineas_del_generico(sesion, empresa_id, codigo)
        )
    centro.activo = False
    sesion.flush()
    return centro_a_json(centro)


def reglas_por_aplicar(sesion: Session, empresa_id: uuid.UUID) -> list[VersionDeRegla]:
    """Las versiones vigentes que todavía vale algún mes abierto de cada ejercicio (124)."""
    abiertos = _ejercicios_abiertos(sesion, empresa_id)
    vigentes = sesion.scalars(
        select(Regla).where(Regla.ejercicio_id.in_(list(abiertos)), Regla.reemplazada_en.is_(None))
    )
    por_aplicar = _por_aplicar(vigentes, lambda r: (r.ejercicio_id, r.generico, r.cuenta), abiertos)
    fijos, pedazos, destinos = partes_de_las_reglas(sesion, [regla.id for regla in por_aplicar])
    bases = _centros_de_las_bases(sesion, abiertos)
    return [
        VersionDeRegla(
            abiertos[regla.ejercicio_id].anio, regla.generico, regla.cuenta, regla.mes_desde,
            _receptores(fijos.get(regla.id, []), pedazos.get(regla.id, []), destinos),
            _por_base(pedazos.get(regla.id, []), regla.ejercicio_id, bases),
        )
        for regla in sorted(por_aplicar, key=lambda r: (r.generico, r.cuenta, r.mes_desde))
    ]


def _ejercicios_abiertos(sesion: Session, empresa_id: uuid.UUID) -> dict[uuid.UUID, Ejercicio]:
    consulta = select(Ejercicio).where(
        Ejercicio.empresa_id == empresa_id, Ejercicio.ultimo_mes_cerrado < MESES
    )
    return {ejercicio.id: ejercicio for ejercicio in sesion.scalars(consulta)}


def _por_aplicar[V: (Regla, VigenciaDeBase)](
    vigentes: Iterable[V], llave: Callable[[V], object], abiertos: Mapping[uuid.UUID, Ejercicio]
) -> list[V]:
    """Las vigentes de cada grupo que todavía vale algún mes abierto de su ejercicio."""
    por_aplicar: list[V] = []
    for grupo in agrupar(vigentes, llave).values():
        ejercicio = abiertos[grupo[0].ejercicio_id]
        por_aplicar += versiones_por_aplicar(grupo, ejercicio.ultimo_mes_cerrado)
    return por_aplicar


def _centros_de_las_bases(
    sesion: Session, abiertos: Mapping[uuid.UUID, Ejercicio]
) -> _BasesPorAplicar:
    """El nombre de cada base y sus centros por aplicar en cada ejercicio, aun en cero (80 y 92)."""
    consulta = (
        select(VigenciaDeBase, BaseDeReparto.nombre)
        .join(BaseDeReparto, BaseDeReparto.id == VigenciaDeBase.base_id)
        .where(
            VigenciaDeBase.ejercicio_id.in_(list(abiertos)), VigenciaDeBase.reemplazada_en.is_(None)
        )
    )
    filas = sesion.execute(consulta).all()
    nombres = {vigencia.base_id: nombre for vigencia, nombre in filas}
    por_aplicar = _por_aplicar(
        [vigencia for vigencia, _ in filas], lambda v: (v.ejercicio_id, v.base_id), abiertos
    )
    valores = valores_por_vigencia(sesion, [vigencia.id for vigencia in por_aplicar])
    centros: dict[tuple[uuid.UUID, uuid.UUID], set[str]] = {}
    for vigencia in por_aplicar:
        de_la_base = centros.setdefault((vigencia.ejercicio_id, vigencia.base_id), set())
        de_la_base.update(centro for centro, _ in valores.get(vigencia.id, []))
    return {llave: (nombres[llave[1]], frozenset(de_base)) for llave, de_base in centros.items()}


def _por_base(
    pedazos: Sequence[PedazoDeRegla], ejercicio_id: uuid.UUID, bases: _BasesPorAplicar
) -> dict[str, frozenset[str]]:
    """Los centros de cada base que un pedazo usa completa, por su nombre (80)."""
    llaves = [(ejercicio_id, pedazo.base_id) for pedazo in pedazos if pedazo.toda_la_base]
    return dict(bases[llave] for llave in llaves if llave in bases)


def _receptores(
    fijos: Sequence[FijoDeRegla], pedazos: Sequence[PedazoDeRegla],
    destinos: Mapping[uuid.UUID, list[str]],
) -> frozenset[str]:
    """Los que recibe por nombre: los fijos, los pedazos enteros y los destinos elegidos (86)."""
    centros = {fijo.centro for fijo in fijos}
    for pedazo in pedazos:
        enteros = [pedazo.centro] if pedazo.centro is not None else []
        centros.update(enteros + destinos.get(pedazo.id, []))
    return frozenset(centros)


def lineas_del_generico(
    sesion: Session, empresa_id: uuid.UUID, generico: str
) -> list[LineaConGenerico]:
    """Las líneas de los ejercicios con algún mes abierto; las de uno cerrado salen de su foto."""
    consulta = (
        select(Linea, Ejercicio.anio, Area.codigo)
        .join(Ejercicio, Ejercicio.id == Linea.ejercicio_id)
        .join(Area, Area.id == Linea.area_id)
        .where(
            Linea.empresa_id == empresa_id, Linea.generico == generico,
            Ejercicio.ultimo_mes_cerrado < MESES,
        )
        .order_by(Ejercicio.anio, Linea.cuenta, Linea.descripcion)
    )
    return [
        LineaConGenerico(anio, linea.cuenta, linea.descripcion, area, generico)
        for linea, anio, area in sesion.execute(consulta)
    ]


@contextmanager
def como_conflicto() -> Iterator[None]:
    """Lo que el dominio rechaza choca con el estado del catálogo: un 409 con su mensaje."""
    try:
        yield
    except ValueError as error:
        raise ErrorDeLaApi(409, str(error)) from error
