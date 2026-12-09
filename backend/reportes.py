"""La ejecución por área: el total, la serie, las mayores variaciones y las cuentas.

Lee las mismas fotos y arma las mismas celdas que el tablero (decisiones 105 a 109 y 136).
"""

import uuid
from collections.abc import Mapping, Sequence
from dataclasses import replace
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.cierre import Mes
from backend.db.modelos import Area
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import dinero_a_texto
from backend.permisos import requiere_permiso
from backend.reglas import agrupar
from backend.tablero import (
    NATURALEZAS, Catalogo, Columnas, Fotos, Suma, areas_que_ve, catalogo_de, celda, celdas,
    cuenta_de, exigir_aprobado_hasta, fotos_hasta, sub_areas, sumar_por, totales,
)
from presupuesto.cuentas import Naturaleza
from presupuesto.variaciones import elegir_mayores_variaciones

ReportesVer = Annotated[Session, Depends(requiere_permiso("reportes.ver"))]
Arboles = Mapping[uuid.UUID, set[uuid.UUID]]  # cada área con todas sus sub-áreas

rutas_de_los_reportes = APIRouter(
    prefix="/empresas/{empresa_id}/ejercicios/{anio}/meses/{mes}/reportes"
)


@rutas_de_los_reportes.get("/ejecucion-por-area")
def ver_la_ejecucion_por_area(
    empresa_id: uuid.UUID, anio: int, mes: Mes, usuario: UsuarioActual, sesion: ReportesVer,
    area_id: uuid.UUID | None = None,
) -> dict[str, Any]:
    """Un área con todas sus sub-áreas (109), de enero al mes elegido (105)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_aprobado_hasta(ejercicio, mes, "los reportes se ven")
    areas = areas_que_ve(sesion, usuario, empresa_id)
    fotos = fotos_hasta(sesion, ejercicio, mes, areas)
    arboles = _arboles(areas)
    con_algo = [area for area in areas.values() if _tiene_algo(fotos, arboles[area.id])]
    elegida = _elegir(area_id, areas, con_algo)
    del_area = None if elegida is None else _del_arbol(fotos, elegida, arboles[elegida])
    return {
        "mes": mes,
        "cerrado": mes <= ejercicio.ultimo_mes_cerrado,
        "areas": [_area_a_json(area) for area in con_algo],
        "area_id": None if elegida is None else str(elegida),
        "naturalezas": [] if del_area is None else _naturalezas(sesion, empresa_id, del_area, mes),
    }


def _arboles(areas: Mapping[uuid.UUID, Area]) -> dict[uuid.UUID, set[uuid.UUID]]:
    """Con el árbol de hoy, también en un mes cerrado (decisión 113)."""
    hijas = agrupar(areas.values(), lambda area: area.area_superior_id)
    return {area_id: {area_id, *sub_areas(area_id, hijas)} for area_id in areas}


def _tiene_algo(fotos: Fotos, arbol: set[uuid.UUID]) -> bool:
    return any(fila.area_id in arbol for filas in fotos.values() for fila in filas)


def _elegir(
    area_id: uuid.UUID | None, areas: Mapping[uuid.UUID, Area], con_algo: Sequence[Area]
) -> uuid.UUID | None:
    """Sin pedir una, la primera con algo, como el tablero; una que no ve no existe (D51)."""
    if area_id is None:
        return con_algo[0].id if con_algo else None
    if area_id not in areas:
        raise ErrorDeLaApi(404, f"No existe el área {area_id}")
    return area_id


def _del_arbol(fotos: Fotos, area_id: uuid.UUID, arbol: set[uuid.UUID]) -> Fotos:
    """Las filas del área y de sus sub-áreas, como si fueran del área (decisión 109)."""
    return {
        mes: [replace(fila, area_id=area_id) for fila in filas if fila.area_id in arbol]
        for mes, filas in fotos.items()
    }


def _naturalezas(
    sesion: Session, empresa_id: uuid.UUID, fotos: Fotos, mes: int
) -> list[dict[str, Any]]:
    """Un bloque por naturaleza, sin ningún total que las mezcle (decisión 107)."""
    rangos = {"mes": range(mes, mes + 1), "acumulado": range(1, mes + 1)}
    por_area = sumar_por(fotos, rangos, cuenta_de)
    por_cuenta = {codigo: c for cuentas in por_area.values() for codigo, c in cuentas.items()}
    catalogo = catalogo_de(sesion, empresa_id, set(por_cuenta), rangos)
    serie = _serie(fotos, catalogo)
    return [
        _naturaleza_a_json(naturaleza, por_cuenta, serie[naturaleza], catalogo)
        for naturaleza in NATURALEZAS
        if naturaleza in serie
    ]


def _serie(fotos: Fotos, catalogo: Catalogo) -> dict[Naturaleza, dict[int, Suma]]:
    """Lo presupuestado y lo real de cada mes, por naturaleza."""
    serie: dict[Naturaleza, dict[int, Suma]] = {}
    for mes, filas in fotos.items():
        for fila in filas:
            naturaleza = catalogo.naturaleza(fila.cuenta)
            meses = serie.setdefault(naturaleza, dict.fromkeys(fotos, Suma()))
            meses[mes] = meses[mes].mas(fila)
    return serie


def _naturaleza_a_json(
    naturaleza: Naturaleza, por_cuenta: Mapping[str, Columnas], serie: Mapping[int, Suma],
    catalogo: Catalogo,
) -> dict[str, Any]:
    """Las mayores variaciones son las del mes elegido, no las del acumulado (decisión 136)."""
    cuentas = {
        codigo: columnas for codigo, columnas in sorted(por_cuenta.items())
        if catalogo.naturaleza(codigo) == naturaleza
    }
    (total,) = totales(cuentas.items(), catalogo)
    del_mes = {codigo: columnas["mes"] for codigo, columnas in cuentas.items()}
    mayores = elegir_mayores_variaciones({c: suma.variacion for c, suma in del_mes.items()})
    return {
        "naturaleza": naturaleza,
        "total": {columna: total[columna] for columna in catalogo.rangos},
        "serie": [_mes_a_json(mes, suma) for mes, suma in serie.items()],
        "mayores_variaciones": [
            {**_cuenta_a_json(c, catalogo), **celda(naturaleza, del_mes[c], catalogo.umbrales)}
            for c in mayores
        ],
        "cuentas": [
            {**_cuenta_a_json(c, catalogo), **celdas(naturaleza, columnas, catalogo)}
            for c, columnas in cuentas.items()
        ],
    }


def _mes_a_json(mes: int, suma: Suma) -> dict[str, Any]:
    return {
        "mes": mes, "presupuesto": dinero_a_texto(suma.presupuesto),
        "real": dinero_a_texto(suma.real),
    }


def _cuenta_a_json(codigo: str, catalogo: Catalogo) -> dict[str, str]:
    return {"cuenta": codigo, "nombre": catalogo.cuentas[codigo].nombre}


def _area_a_json(area: Area) -> dict[str, Any]:
    return {
        "area_id": str(area.id),
        "codigo": area.codigo,
        "nombre": area.nombre,
        "area_superior_id": str(area.area_superior_id) if area.area_superior_id else None,
    }
