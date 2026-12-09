"""El tablero de cada área: lo ejecutado contra lo presupuestado, por cuenta (decisiones 19 y 105).

Suma la foto de cada mes, con el área que guardó cada fila (decisión 99); la lectura la da
el dominio con los umbrales de la empresa (decisiones 47 y 104).
"""

import uuid
from collections.abc import Callable, Iterable, Mapping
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
from backend.reglas import agrupar
from presupuesto.cuentas import Naturaleza
from presupuesto.lectura import Umbrales, leer_ejecucion, porcentaje_ejecutado

TableroVer = Annotated[Session, Depends(requiere_permiso("tablero.ver"))]
# Un total por naturaleza, en este orden, y ninguno que las mezcle (decisión 107).
NATURALEZAS = (Naturaleza.INGRESO, Naturaleza.COSTO, Naturaleza.GASTO)
CENTESIMO = Decimal("0.01")
Rangos = Mapping[str, range]  # los meses del mes, del período y del acumulado
Fotos = Mapping[int, list[FilaDeLaFoto]]  # la foto de cada mes del acumulado
Aviso = tuple[str, str, str]  # (genérico, cuenta, motivo)

rutas_del_tablero = APIRouter(
    prefix="/empresas/{empresa_id}/ejercicios/{anio}/meses/{mes}/tablero"
)


@dataclass(frozen=True)
class Suma:
    presupuesto: Decimal = CERO
    real: Decimal = CERO

    def mas(self, otra: "Suma | FilaDeLaFoto") -> "Suma":
        return Suma(self.presupuesto + otra.presupuesto, self.real + otra.real)

    @property
    def variacion(self) -> Decimal:
        """Lo real menos lo presupuestado, con el mismo signo en toda cuenta (decisión 106)."""
        return self.real - self.presupuesto


Columnas = dict[str, Suma]  # una suma por cada rango


@dataclass(frozen=True)
class Catalogo:
    """Lo que necesita cada área para escribirse: sus cuentas, los umbrales y los rangos."""

    cuentas: Mapping[str, Cuenta]
    umbrales: Umbrales
    rangos: Rangos

    def naturaleza(self, codigo: str) -> Naturaleza:
        return Naturaleza(self.cuentas[codigo].naturaleza)


@rutas_del_tablero.get("")
def ver_tablero(
    empresa_id: uuid.UUID, anio: int, mes: Mes, usuario: UsuarioActual, sesion: TableroVer
) -> dict[str, Any]:
    """El mes, lo que va de su período y el acumulado desde enero (decisión 105)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_aprobado_hasta(ejercicio, mes, "el tablero se ve")
    rangos = _rangos(sesion, ejercicio, mes)
    areas = areas_que_ve(sesion, usuario, empresa_id)
    fotos = fotos_hasta(sesion, ejercicio, mes, areas)
    return {
        "mes": mes,
        "cerrado": mes <= ejercicio.ultimo_mes_cerrado,
        **{columna: _rango_a_json(rangos[columna]) for columna in ("periodo", "acumulado")},
        "areas": _areas_a_json(sesion, empresa_id, areas, fotos, rangos),
    }


def areas_que_ve(
    sesion: Session, usuario: uuid.UUID, empresa_id: uuid.UUID
) -> dict[uuid.UUID, Area]:
    """Las de sus accesos con sus sub-áreas, por código; sin áreas, las ve todas (52)."""
    visibles = areas_visibles(sesion, usuario, empresa_id)
    consulta = select(Area).where(Area.empresa_id == empresa_id)
    if visibles:
        consulta = consulta.where(Area.id.in_(visibles))
    return {area.id: area for area in sesion.scalars(consulta.order_by(Area.codigo))}


def exigir_aprobado_hasta(ejercicio: Ejercicio, mes: int, lo_que_se_ve: str) -> None:
    """Contra el presupuesto aprobado (108) y hasta el mes abierto (105)."""
    if ejercicio.estado != "APROBADO":
        raise ErrorDeLaApi(
            409,
            f"El presupuesto de {ejercicio.anio} no está aprobado:"
            f" {lo_que_se_ve} desde que se aprueba",
        )
    exigir_hasta_el_mes_abierto(ejercicio, mes)


def fotos_hasta(
    sesion: Session, ejercicio: Ejercicio, mes: int, areas: Mapping[uuid.UUID, Area]
) -> dict[int, list[FilaDeLaFoto]]:
    """La foto de cada mes de enero a ese, pedida una sola vez, con las filas de esas áreas."""
    return {
        del_mes: [fila for fila in foto_del_mes(sesion, ejercicio, del_mes)
                  if fila.area_id in areas]
        for del_mes in range(1, mes + 1)
    }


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


def sumar_por[K](
    fotos: Fotos, rangos: Rangos, llave: Callable[[FilaDeLaFoto], K | None]
) -> dict[uuid.UUID, dict[K, Columnas]]:
    """Lo de cada área sumado por llave en cada rango; una fila sin llave no se suma."""
    por_area: dict[uuid.UUID, dict[K, Columnas]] = {}
    for columna, meses in rangos.items():
        for fila in (fila for mes in meses for fila in fotos[mes]):
            clave = llave(fila)
            if clave is None:
                continue
            columnas = por_area.setdefault(fila.area_id, {}).setdefault(clave, _vacias(rangos))
            columnas[columna] = columnas[columna].mas(fila)
    return por_area


def cuenta_de(fila: FilaDeLaFoto) -> str:
    return fila.cuenta


def _aviso(fila: FilaDeLaFoto) -> Aviso | None:
    """Lo que se quedó en el genérico, con su motivo (decisiones 12, 45, 82 y 102)."""
    if fila.motivo is None or fila.origen is None:
        return None
    return (fila.origen, fila.cuenta, fila.motivo)


def _vacias(rangos: Rangos) -> Columnas:
    return {columna: Suma() for columna in rangos}


def _areas_a_json(
    sesion: Session, empresa_id: uuid.UUID, areas: Mapping[uuid.UUID, Area], fotos: Fotos,
    rangos: Rangos,
) -> list[dict[str, Any]]:
    """Cada área con algo, propio o de abajo; cada sub-área sale como su propia área (109)."""
    por_area = sumar_por(fotos, rangos, cuenta_de)
    avisos = sumar_por(fotos, rangos, _aviso)
    codigos = {codigo for cuentas in por_area.values() for codigo in cuentas}
    catalogo = catalogo_de(sesion, empresa_id, codigos, rangos)
    hijas = agrupar(areas.values(), lambda area: area.area_superior_id)
    abajo = {area_id: sub_areas(area_id, hijas) for area_id in areas}
    return [
        {
            **_area_a_json(area, por_area.get(area.id, {}), avisos.get(area.id, {}), catalogo),
            "totales_con_sub_areas": _con_sub_areas(area.id, abajo[area.id], por_area, catalogo),
        }
        for area in areas.values()
        if any(area_id in por_area for area_id in (area.id, *abajo[area.id]))
    ]


def catalogo_de(
    sesion: Session, empresa_id: uuid.UUID, codigos: set[str], rangos: Rangos
) -> Catalogo:
    empresa = sesion.get_one(Empresa, empresa_id)
    consulta = select(Cuenta).where(Cuenta.empresa_id == empresa_id, Cuenta.codigo.in_(codigos))
    return Catalogo(
        {cuenta.codigo: cuenta for cuenta in sesion.scalars(consulta)},
        Umbrales(empresa.umbral_superior, empresa.umbral_inferior),
        rangos,
    )


def sub_areas(
    area_id: uuid.UUID, hijas: Mapping[uuid.UUID | None, list[Area]]
) -> set[uuid.UUID]:
    """Todas sus sub-áreas, a cualquier nivel (decisión 25)."""
    abajo: set[uuid.UUID] = set()
    pendientes = [area_id]
    while pendientes:
        nuevas = [h.id for h in hijas.get(pendientes.pop(), []) if h.id not in abajo | {area_id}]
        abajo.update(nuevas)
        pendientes.extend(nuevas)
    return abajo


def _con_sub_areas(
    area_id: uuid.UUID, abajo: set[uuid.UUID],
    por_area: Mapping[uuid.UUID, dict[str, Columnas]], catalogo: Catalogo,
) -> list[dict[str, Any]] | None:
    """Lo propio más todo lo de abajo, por naturaleza; None si no tiene sub-áreas (109).

    Baja por el árbol de hoy, aun en un mes cerrado; lo propio sí sale de su foto (113).
    """
    if not abajo:
        return None
    cuentas = [
        cuenta
        for de_un_area in (area_id, *abajo)
        for cuenta in por_area.get(de_un_area, {}).items()
    ]
    return totales(cuentas, catalogo)


def _area_a_json(
    area: Area, columnas_por_cuenta: Mapping[str, Columnas],
    avisos: Mapping[Aviso, Columnas], catalogo: Catalogo,
) -> dict[str, Any]:
    return {
        "area_id": str(area.id),
        "codigo": area.codigo,
        "nombre": area.nombre,
        "area_superior_id": str(area.area_superior_id) if area.area_superior_id else None,
        "cuentas": [
            {
                "cuenta": codigo,
                "nombre": catalogo.cuentas[codigo].nombre,
                "naturaleza": catalogo.naturaleza(codigo),
                **celdas(catalogo.naturaleza(codigo), columnas_por_cuenta[codigo], catalogo),
            }
            for codigo in sorted(columnas_por_cuenta)
        ],
        "totales": totales(columnas_por_cuenta.items(), catalogo),
        "avisos": [_aviso_a_json(aviso, avisos[aviso]) for aviso in sorted(avisos)],
    }


def totales(
    columnas_por_cuenta: Iterable[tuple[str, Columnas]], catalogo: Catalogo
) -> list[dict[str, Any]]:
    """Las cuentas de cada naturaleza sumadas, con su propia lectura (decisión 107)."""
    por_naturaleza: dict[Naturaleza, Columnas] = {}
    for codigo, columnas in columnas_por_cuenta:
        total = por_naturaleza.setdefault(catalogo.naturaleza(codigo), _vacias(catalogo.rangos))
        for columna, suma in columnas.items():
            total[columna] = total[columna].mas(suma)
    return [
        {"naturaleza": naturaleza, **celdas(naturaleza, por_naturaleza[naturaleza], catalogo)}
        for naturaleza in NATURALEZAS
        if naturaleza in por_naturaleza
    ]


def celdas(naturaleza: Naturaleza, columnas: Columnas, catalogo: Catalogo) -> dict[str, Any]:
    return {
        columna: celda(naturaleza, suma, catalogo.umbrales) for columna, suma in columnas.items()
    }


def celda(naturaleza: Naturaleza, suma: Suma, umbrales: Umbrales) -> dict[str, Any]:
    """Lo que dice una suma, igual en el tablero y en los reportes (decisiones 100 a 106)."""
    porcentaje = porcentaje_ejecutado(suma.presupuesto, suma.real)
    return {
        "presupuesto": dinero_a_texto(suma.presupuesto),
        "real": dinero_a_texto(suma.real),
        "variacion": dinero_a_texto(suma.variacion),
        "porcentaje": None if porcentaje is None else _porcentaje_a_texto(porcentaje),
        "lectura": leer_ejecucion(naturaleza, suma.presupuesto, suma.real, umbrales),
    }


def _porcentaje_a_texto(porcentaje: Decimal) -> str:
    """Con 2 decimales para la pantalla; la lectura ya usó el porcentaje sin redondear."""
    return str(porcentaje.quantize(CENTESIMO, ROUND_HALF_UP))


def _aviso_a_json(aviso: Aviso, columnas: Columnas) -> dict[str, Any]:
    """Mes, período y acumulado, como una cuenta, aunque ese mes no haya pasado (110)."""
    generico, cuenta, motivo = aviso
    return {
        "generico": generico,
        "cuenta": cuenta,
        "motivo": motivo,
        **{
            columna: {"presupuesto": dinero_a_texto(suma.presupuesto),
                      "real": dinero_a_texto(suma.real)}
            for columna, suma in columnas.items()
        },
    }


def _rango_a_json(meses: range) -> dict[str, int]:
    return {"mes_desde": meses.start, "mes_hasta": meses.stop - 1}
