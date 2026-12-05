"""El tablero de cada área: lo ejecutado contra lo presupuestado, por cuenta (decisiones 19 y 105).

Suma la foto de cada mes, con el área que guardó cada fila (decisión 99); la lectura la da
el dominio con los umbrales de la empresa (decisiones 47 y 104).
"""

import uuid
from collections.abc import Iterable, Mapping
from dataclasses import dataclass
from decimal import ROUND_HALF_UP, Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.cierre import FilaDeLaFoto, Mes, exigir_hasta_el_mes_abierto, foto_del_mes
from backend.db.modelos import Area, Cuenta, Ejercicio, Empresa, Periodo
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import CERO, areas_visibles, dinero_a_texto
from backend.permisos import requiere_permiso
from presupuesto.cuentas import Naturaleza
from presupuesto.lectura import Umbrales, leer_ejecucion, porcentaje_ejecutado

TableroVer = Annotated[Session, Depends(requiere_permiso("tablero.ver"))]
# Un total por naturaleza, en este orden, y ninguno que las mezcle (decisión 107).
NATURALEZAS = (Naturaleza.INGRESO, Naturaleza.COSTO, Naturaleza.GASTO)
CENTESIMO = Decimal("0.01")
Rangos = Mapping[str, range]  # los meses del mes, del período y del acumulado

rutas_del_tablero = APIRouter(
    prefix="/empresas/{empresa_id}/ejercicios/{anio}/meses/{mes}/tablero"
)


@dataclass(frozen=True)
class Suma:
    presupuesto: Decimal = CERO
    real: Decimal = CERO

    def mas(self, otra: "Suma | FilaDeLaFoto") -> "Suma":
        return Suma(self.presupuesto + otra.presupuesto, self.real + otra.real)


Columnas = dict[str, Suma]  # una suma por cada rango


@rutas_del_tablero.get("")
def ver_tablero(
    empresa_id: uuid.UUID, anio: int, mes: Mes, usuario: UsuarioActual, sesion: TableroVer
) -> dict[str, Any]:
    """El mes, lo que va de su período y el acumulado desde enero (decisión 105)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    _validar_el_tablero(ejercicio, mes)
    rangos = _rangos(sesion, ejercicio, mes)
    visibles = set(areas_visibles(sesion, usuario, empresa_id))
    fotos = {
        del_mes: [fila for fila in foto_del_mes(sesion, ejercicio, del_mes)
                  if not visibles or fila.area_id in visibles]
        for del_mes in rangos["acumulado"]
    }
    return {
        "mes": mes,
        "cerrado": mes <= ejercicio.ultimo_mes_cerrado,
        **{columna: _rango_a_json(rangos[columna]) for columna in ("periodo", "acumulado")},
        "areas": _areas_a_json(sesion, empresa_id, _por_area(fotos, rangos), rangos),
    }


def _validar_el_tablero(ejercicio: Ejercicio, mes: int) -> None:
    """Contra el presupuesto aprobado (108) y hasta el mes abierto (105)."""
    if ejercicio.estado != "APROBADO":
        raise ErrorDeLaApi(
            409,
            f"El presupuesto de {ejercicio.anio} no está aprobado:"
            " el tablero se ve desde que se aprueba",
        )
    exigir_hasta_el_mes_abierto(ejercicio, mes)


def _rangos(sesion: Session, ejercicio: Ejercicio, mes: int) -> dict[str, range]:
    """Aprobado el ejercicio, sus períodos cubren los 12 meses (decisión 60)."""
    consulta = select(Periodo.mes_desde).where(
        Periodo.ejercicio_id == ejercicio.id, Periodo.mes_desde <= mes, Periodo.mes_hasta >= mes
    )
    return {
        "mes": range(mes, mes + 1),
        "periodo": range(sesion.scalars(consulta).one(), mes + 1),
        "acumulado": range(1, mes + 1),
    }


def _por_area(
    fotos: Mapping[int, list[FilaDeLaFoto]], rangos: Rangos
) -> dict[uuid.UUID, dict[str, Columnas]]:
    """Lo de cada cuenta de cada área, sumado en cada rango."""
    por_area: dict[uuid.UUID, dict[str, Columnas]] = {}
    for columna, meses in rangos.items():
        for fila in (fila for mes in meses for fila in fotos[mes]):
            cuentas = por_area.setdefault(fila.area_id, {})
            columnas = cuentas.setdefault(fila.cuenta, _vacias(rangos))
            columnas[columna] = columnas[columna].mas(fila)
    return por_area


def _vacias(rangos: Rangos) -> Columnas:
    return {columna: Suma() for columna in rangos}


def _areas_a_json(
    sesion: Session, empresa_id: uuid.UUID, por_area: Mapping[uuid.UUID, dict[str, Columnas]],
    rangos: Rangos,
) -> list[dict[str, Any]]:
    empresa = sesion.get_one(Empresa, empresa_id)
    umbrales = Umbrales(empresa.umbral_superior, empresa.umbral_inferior)
    codigos = {codigo for cuentas in por_area.values() for codigo in cuentas}
    cuentas = {
        cuenta.codigo: cuenta
        for cuenta in sesion.scalars(
            select(Cuenta).where(Cuenta.empresa_id == empresa_id, Cuenta.codigo.in_(codigos))
        )
    }
    areas = sesion.scalars(select(Area).where(Area.id.in_(por_area)).order_by(Area.codigo))
    return [_area_a_json(area, por_area[area.id], cuentas, umbrales, rangos) for area in areas]


def _area_a_json(
    area: Area, columnas_por_cuenta: Mapping[str, Columnas], cuentas: Mapping[str, Cuenta],
    umbrales: Umbrales, rangos: Rangos,
) -> dict[str, Any]:
    naturalezas = {codigo: Naturaleza(cuentas[codigo].naturaleza) for codigo in columnas_por_cuenta}
    return {
        "area_id": str(area.id),
        "codigo": area.codigo,
        "nombre": area.nombre,
        "area_superior_id": str(area.area_superior_id) if area.area_superior_id else None,
        "cuentas": [
            {
                "cuenta": codigo,
                "nombre": cuentas[codigo].nombre,
                "naturaleza": naturalezas[codigo],
                **_celdas(naturalezas[codigo], columnas_por_cuenta[codigo], umbrales),
            }
            for codigo in sorted(columnas_por_cuenta)
        ],
        "totales": _totales(columnas_por_cuenta.items(), naturalezas, umbrales, rangos),
    }


def _totales(
    columnas_por_cuenta: Iterable[tuple[str, Columnas]], naturalezas: Mapping[str, Naturaleza],
    umbrales: Umbrales, rangos: Rangos,
) -> list[dict[str, Any]]:
    """Las cuentas de cada naturaleza sumadas, con su propia lectura (decisión 107)."""
    por_naturaleza: dict[Naturaleza, Columnas] = {}
    for codigo, columnas in columnas_por_cuenta:
        total = por_naturaleza.setdefault(naturalezas[codigo], _vacias(rangos))
        for columna, suma in columnas.items():
            total[columna] = total[columna].mas(suma)
    return [
        {"naturaleza": naturaleza, **_celdas(naturaleza, por_naturaleza[naturaleza], umbrales)}
        for naturaleza in NATURALEZAS
        if naturaleza in por_naturaleza
    ]


def _celdas(naturaleza: Naturaleza, columnas: Columnas, umbrales: Umbrales) -> dict[str, Any]:
    return {columna: _celda(naturaleza, suma, umbrales) for columna, suma in columnas.items()}


def _celda(naturaleza: Naturaleza, suma: Suma, umbrales: Umbrales) -> dict[str, Any]:
    """La variación es lo real menos lo presupuestado, en toda cuenta (decisión 106)."""
    porcentaje = porcentaje_ejecutado(suma.presupuesto, suma.real)
    return {
        "presupuesto": dinero_a_texto(suma.presupuesto),
        "real": dinero_a_texto(suma.real),
        "variacion": dinero_a_texto(suma.real - suma.presupuesto),
        "porcentaje": None if porcentaje is None else _porcentaje_a_texto(porcentaje),
        "lectura": leer_ejecucion(naturaleza, suma.presupuesto, suma.real, umbrales),
    }


def _porcentaje_a_texto(porcentaje: Decimal) -> str:
    """Con 2 decimales para la pantalla; la lectura ya usó el porcentaje sin redondear."""
    return str(porcentaje.quantize(CENTESIMO, ROUND_HALF_UP))


def _rango_a_json(meses: range) -> dict[str, int]:
    return {"mes_desde": meses.start, "mes_hasta": meses.stop - 1}
