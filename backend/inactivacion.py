"""Inactivar un área o un centro en vez de borrarlo (decisiones 39, 123 y 124)."""

import uuid
from collections.abc import Iterator, Mapping, Sequence
from contextlib import contextmanager
from typing import Any

from fastapi import APIRouter
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.areas import area_a_json
from backend.catalogos_por_archivo import CatalogoEditar, areas_del_catalogo
from backend.centros import centro_a_json
from backend.centros_por_archivo import centros_del_catalogo
from backend.db.modelos import Area, Centro, Ejercicio, FijoDeRegla, Linea, PedazoDeRegla, Regla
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
    abiertos = {
        ejercicio.id: ejercicio
        for ejercicio in sesion.scalars(
            select(Ejercicio).where(
                Ejercicio.empresa_id == empresa_id, Ejercicio.ultimo_mes_cerrado < MESES
            )
        )
    }
    vigentes = sesion.scalars(
        select(Regla).where(Regla.ejercicio_id.in_(list(abiertos)), Regla.reemplazada_en.is_(None))
    )
    por_aplicar: list[Regla] = []
    for grupo in agrupar(vigentes, lambda r: (r.ejercicio_id, r.generico, r.cuenta)).values():
        ultimo_mes_cerrado = abiertos[grupo[0].ejercicio_id].ultimo_mes_cerrado
        por_aplicar += versiones_por_aplicar(grupo, ultimo_mes_cerrado)
    fijos, pedazos, destinos = partes_de_las_reglas(sesion, [regla.id for regla in por_aplicar])
    return [
        VersionDeRegla(
            abiertos[regla.ejercicio_id].anio, regla.generico, regla.cuenta, regla.mes_desde,
            _receptores(fijos.get(regla.id, []), pedazos.get(regla.id, []), destinos),
        )
        for regla in sorted(por_aplicar, key=lambda r: (r.generico, r.cuenta, r.mes_desde))
    ]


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
