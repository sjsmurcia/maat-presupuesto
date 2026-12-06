"""La foto del cierre de un mes: lo presupuestado y lo real, repartidos con las reglas de ese mes.

El borde arma los datos y el dominio reparte (decisiones 12, 21, 45, 82, 97, 99, 102 y 103).
"""

import uuid
from collections.abc import Callable, Iterable, Iterator, Mapping, Sequence
from dataclasses import dataclass, replace
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends, Path
from sqlalchemy import func, select
from sqlalchemy.orm import Session

import presupuesto.distribucion as distribucion
from backend.ajustes import lineas_por_clave, vigente_por_linea
from backend.auth import UsuarioActual
from backend.bases import valores_por_vigencia
from backend.db.modelos import (
    Carga, Centro, Cierre, Ejercicio, FijoDeRegla, FotoDelCierre, MovimientoReal,
    PedazoDeRegla, Regla, Usuario, VigenciaDeBase,
)
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import CERO, dinero_a_texto
from backend.permisos import requiere_permiso
from backend.reglas import UNO, agrupar, partes_de_las_reglas
from presupuesto.cierre import repartir_monto
from presupuesto.clasificacion import Destino, TipoCeco
from presupuesto.meses import MESES
from presupuesto.versiones import ConMesDesde, version_del_mes

CierreEjecutar = Annotated[Session, Depends(requiere_permiso("cierre.ejecutar"))]
Mes = Annotated[int, Path(ge=1, le=MESES)]
# El dominio no sabe de bases: este motivo lo pone el borde (decisión 82).
BASE_SIN_VALORES = "BASE_SIN_VALORES"
Clave = tuple[str, str]  # (genérico, cuenta)
# None: la regla existe, pero su base no tiene valores ese mes.
ReglasDelMes = Mapping[Clave, distribucion.Regla | None]

rutas_del_cierre = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/meses/{mes}/cierre")


@dataclass(frozen=True)
class FilaDeLaFoto:
    """Lo que le tocó de una cuenta a un centro, o a un área sin centro (decisiones 97 y 99)."""

    cuenta: str
    area_id: uuid.UUID
    centro: str | None
    origen: str | None  # donde cayó el monto: el mismo centro o el genérico que lo repartió
    destino: str
    motivo: str | None = None
    presupuesto: Decimal = CERO
    real: Decimal = CERO

    @property
    def clave(self) -> tuple[str, uuid.UUID, str | None, str | None, str | None]:
        return (self.cuenta, self.area_id, self.centro, self.origen, self.motivo)


@rutas_del_cierre.get("")
def ver_cierre(
    empresa_id: uuid.UUID, anio: int, mes: Mes, sesion: CierreEjecutar
) -> dict[str, Any]:
    """Un mes cerrado devuelve su foto (21); el abierto se calcula sin guardar nada."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_hasta_el_mes_abierto(ejercicio, mes)
    cerrado = mes <= ejercicio.ultimo_mes_cerrado
    return foto_a_json(mes, cerrado, foto_del_mes(sesion, ejercicio, mes))


def exigir_hasta_el_mes_abierto(ejercicio: Ejercicio, mes: int) -> None:
    """Un mes posterior al abierto todavía no tiene foto (decisión 46)."""
    abierto = ejercicio.ultimo_mes_cerrado + 1
    if mes > abierto:
        raise ErrorDeLaApi(
            409, f"El mes {mes} todavía no está abierto: el mes abierto es el {abierto}"
        )


def foto_del_mes(sesion: Session, ejercicio: Ejercicio, mes: int) -> list[FilaDeLaFoto]:
    """La guardada de un mes cerrado (21); la del abierto se calcula sin guardar nada."""
    if mes <= ejercicio.ultimo_mes_cerrado:
        return foto_guardada(sesion, ejercicio, mes)
    return calcular_la_foto(sesion, ejercicio, mes)


@rutas_del_cierre.post("", status_code=201)
def cerrar_mes(
    empresa_id: uuid.UUID, anio: int, mes: Mes, usuario: UsuarioActual, sesion: CierreEjecutar
) -> dict[str, Any]:
    """Guarda la foto del mes abierto, que ya no se modifica, y abre el siguiente (21 y 46).

    Todo va en la transacción de la petición: se guarda entero o no se guarda nada.
    """
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    sesion.refresh(ejercicio, with_for_update=True)  # dos cierres a la vez: el segundo espera
    _validar_el_cierre(sesion, ejercicio, mes)
    filas = calcular_la_foto(sesion, ejercicio, mes)
    cierre = Cierre(empresa_id=empresa_id, ejercicio_id=ejercicio.id, mes=mes, cerrado_por=usuario)
    sesion.add(cierre)
    sesion.flush()
    sesion.add_all(_fila_guardada(cierre, fila) for fila in filas)
    ejercicio.ultimo_mes_cerrado = mes
    sesion.flush()
    sesion.refresh(cierre)  # la fecha del cierre sale de la base
    email = sesion.scalar(select(Usuario.email).where(Usuario.id == usuario))
    return _resumen(cierre, email, filas)


def _validar_el_cierre(sesion: Session, ejercicio: Ejercicio, mes: int) -> None:
    """Con el presupuesto aprobado (95), solo el mes abierto (46) y con lo real cargado (96)."""
    anio = ejercicio.anio
    if ejercicio.estado != "APROBADO":
        mensaje = f"El presupuesto de {anio} no está aprobado: no se puede cerrar el mes"
        raise ErrorDeLaApi(409, mensaje)
    if ejercicio.ultimo_mes_cerrado >= MESES:
        mensaje = f"El ejercicio {anio} tiene los 12 meses cerrados: ya no hay mes que cerrar"
        raise ErrorDeLaApi(409, mensaje)
    abierto = ejercicio.ultimo_mes_cerrado + 1
    if mes != abierto:
        raise ErrorDeLaApi(409, f"Solo se cierra el mes abierto ({abierto})")
    vigente = select(Carga.id).where(
        Carga.ejercicio_id == ejercicio.id, Carga.mes == mes, Carga.reemplazada_en.is_(None)
    )
    if sesion.scalar(vigente) is None:
        raise ErrorDeLaApi(409, "Carga lo real del mes antes de cerrarlo")


def calcular_la_foto(sesion: Session, ejercicio: Ejercicio, mes: int) -> list[FilaDeLaFoto]:
    """Lo presupuestado y lo real del mes se reparten con la misma regla (decisión 97)."""
    consulta = select(Centro).where(Centro.empresa_id == ejercicio.empresa_id)
    centros = {centro.codigo: centro for centro in sesion.scalars(consulta)}
    reglas = reglas_del_mes(sesion, ejercicio, mes)
    directo, compartido = _presupuesto_del_mes(sesion, ejercicio, mes)
    filas = [
        *_filas_del_real(_real_del_mes(sesion, ejercicio, mes), centros, reglas),
        *_filas_del_directo(directo),
        *_filas_del_compartido(compartido, centros, reglas),
    ]
    return sumar_filas(filas)


def _real_del_mes(sesion: Session, ejercicio: Ejercicio, mes: int) -> list[Any]:
    """La carga vigente del mes sumada por cuenta y centro (41), sin lo que suma cero (103)."""
    total = func.sum(MovimientoReal.monto)
    consulta = (
        select(MovimientoReal.cuenta, MovimientoReal.centro, total)
        .join(Carga, Carga.id == MovimientoReal.carga_id)
        .where(Carga.ejercicio_id == ejercicio.id, Carga.mes == mes)
        .where(Carga.reemplazada_en.is_(None))
        .group_by(MovimientoReal.cuenta, MovimientoReal.centro)
        .having(total != 0)
    )
    return list(sesion.execute(consulta))


def _presupuesto_del_mes(
    sesion: Session, ejercicio: Ejercicio, mes: int
) -> tuple[list[Any], list[Any]]:
    """El vigente del mes por cuenta: lo directo por área y lo compartido por genérico (118).

    Lo que suma cero no deja fila (decisión 103).
    """
    lineas = lineas_por_clave(sesion, ejercicio)
    vigente = vigente_por_linea(sesion, ejercicio, lineas)
    directo: dict[tuple[str, Any], Decimal] = {}
    compartido: dict[tuple[str, Any], Decimal] = {}
    for linea in lineas.values():
        sumas, por = (compartido, linea.generico) if linea.generico else (directo, linea.area_id)
        clave = (linea.cuenta, por)
        sumas[clave] = sumas.get(clave, CERO) + vigente[linea.id][mes - 1]
    return _sin_ceros(directo), _sin_ceros(compartido)


def _sin_ceros(sumas: Mapping[tuple[str, Any], Decimal]) -> list[tuple[str, Any, Decimal]]:
    return [(cuenta, por, monto) for (cuenta, por), monto in sumas.items() if monto != 0]


def _filas_del_real(
    sumas: Iterable[Any], centros: Mapping[str, Centro], reglas: ReglasDelMes
) -> Iterator[FilaDeLaFoto]:
    for cuenta, centro, monto in sumas:
        for fila, parte in _repartir(cuenta, centro, monto, centros, reglas):
            yield replace(fila, real=parte)


def _filas_del_directo(sumas: Iterable[Any]) -> Iterator[FilaDeLaFoto]:
    """Una línea sin genérico es presupuesto directo de su área, sin centro (decisión 97)."""
    for cuenta, area_id, monto in sumas:
        yield FilaDeLaFoto(cuenta, area_id, None, None, Destino.DIRECTO, presupuesto=monto)


def _filas_del_compartido(
    sumas: Iterable[Any], centros: Mapping[str, Centro], reglas: ReglasDelMes
) -> Iterator[FilaDeLaFoto]:
    for cuenta, generico, monto in sumas:
        for fila, parte in _repartir(cuenta, generico, monto, centros, reglas):
            yield replace(fila, presupuesto=parte)


def _repartir(
    cuenta: str, centro: str, monto: Decimal, centros: Mapping[str, Centro],
    reglas: ReglasDelMes,
) -> list[tuple[FilaDeLaFoto, Decimal]]:
    """Una regla cuya base no tiene valores ese mes reparte como sin regla (decisión 82)."""
    clave = (centro, cuenta)
    regla = reglas.get(clave)
    reparto = repartir_monto(centro, TipoCeco(centros[centro].tipo), monto, regla)
    motivo = BASE_SIN_VALORES if clave in reglas and regla is None else reparto.motivo
    return [
        (
            FilaDeLaFoto(
                cuenta, centros[parte.ceco].area_id, parte.ceco, centro, reparto.destino, motivo
            ),
            parte.monto,
        )
        for parte in reparto.asignaciones
    ]


def reglas_del_mes(
    sesion: Session, ejercicio: Ejercicio, mes: int
) -> dict[Clave, distribucion.Regla | None]:
    """La versión de cada regla que vale en el mes (decisión 84), lista para el dominio."""
    vigentes = sesion.scalars(
        select(Regla).where(Regla.ejercicio_id == ejercicio.id, Regla.reemplazada_en.is_(None))
    )
    del_mes = _versiones_del_mes(vigentes, lambda regla: (regla.generico, regla.cuenta), mes)
    fijos, pedazos, destinos = partes_de_las_reglas(sesion, [r.id for r in del_mes.values()])
    valores = _valores_del_mes(sesion, ejercicio, mes)
    return {
        clave: _regla_del_dominio(
            fijos.get(regla.id, []), pedazos.get(regla.id, []), destinos, valores
        )
        for clave, regla in del_mes.items()
    }


def _versiones_del_mes[K, V: ConMesDesde](
    versiones: Iterable[V], llave: Callable[[V], K], mes: int
) -> dict[K, V]:
    por_llave = {
        clave: version_del_mes(grupo, mes) for clave, grupo in agrupar(versiones, llave).items()
    }
    return {clave: version for clave, version in por_llave.items() if version is not None}


def _valores_del_mes(
    sesion: Session, ejercicio: Ejercicio, mes: int
) -> dict[uuid.UUID, dict[str, Decimal]]:
    """Los valores de cada base en el mes; una base sin versión ese mes no aparece (82)."""
    vigentes = sesion.scalars(
        select(VigenciaDeBase).where(
            VigenciaDeBase.ejercicio_id == ejercicio.id, VigenciaDeBase.reemplazada_en.is_(None)
        )
    )
    del_mes = _versiones_del_mes(vigentes, lambda vigencia: vigencia.base_id, mes)
    valores = valores_por_vigencia(sesion, [vigencia.id for vigencia in del_mes.values()])
    return {base_id: dict(valores.get(v.id, [])) for base_id, v in del_mes.items()}


def _regla_del_dominio(
    fijos: Sequence[FijoDeRegla], pedazos: Sequence[PedazoDeRegla],
    destinos: Mapping[uuid.UUID, list[str]], valores: Mapping[uuid.UUID, dict[str, Decimal]],
) -> distribucion.Regla | None:
    """None si un pedazo se queda sin valores de su base ese mes (decisiones 82 y 102)."""
    en_orden = sorted(pedazos, key=lambda pedazo: pedazo.orden)
    convertidos = [_pedazo_del_dominio(p, destinos.get(p.id, []), valores) for p in en_orden]
    completos = tuple(pedazo for pedazo in convertidos if pedazo is not None)
    if len(completos) < len(convertidos):
        return None
    montos_fijos = tuple(distribucion.MontoFijo(fijo.centro, fijo.monto) for fijo in fijos)
    return distribucion.Regla(completos, montos_fijos)


def _pedazo_del_dominio(
    pedazo: PedazoDeRegla, destinos: list[str], valores: Mapping[uuid.UUID, dict[str, Decimal]]
) -> distribucion.Pedazo | None:
    """Entero a un centro, o con los valores de su base ese mes: toda o sus destinos (80).

    Un destino que no está en la versión de ese mes no recibe nada (decisión 102).
    """
    if pedazo.centro is not None:
        entero = (distribucion.Receptor(pedazo.centro, UNO),)
        return distribucion.Pedazo(pedazo.porcentaje, entero)
    de_la_base = valores.get(pedazo.base_id, {}) if pedazo.base_id is not None else {}
    centros = list(de_la_base) if pedazo.toda_la_base else destinos
    receptores = tuple(
        distribucion.Receptor(centro, de_la_base[centro])
        for centro in centros
        if centro in de_la_base
    )
    if sum((receptor.valor for receptor in receptores), Decimal(0)) == 0:
        return None
    return distribucion.Pedazo(pedazo.porcentaje, receptores)


def sumar_filas(filas: Iterable[FilaDeLaFoto]) -> list[FilaDeLaFoto]:
    """Una fila por clave de la foto, con lo presupuestado y lo real juntos."""
    por_clave: dict[tuple[Any, ...], FilaDeLaFoto] = {}
    for fila in filas:
        previa = por_clave.get(fila.clave)
        por_clave[fila.clave] = fila if previa is None else replace(
            previa, presupuesto=previa.presupuesto + fila.presupuesto, real=previa.real + fila.real
        )
    return sorted(por_clave.values(), key=_orden)


def _orden(fila: FilaDeLaFoto) -> tuple[str, ...]:
    """Por cuenta y centro; lo directo de un área, sin centro, va primero."""
    return (fila.cuenta, fila.centro or "", fila.origen or "", fila.motivo or "", str(fila.area_id))


def foto_guardada(sesion: Session, ejercicio: Ejercicio, mes: int) -> list[FilaDeLaFoto]:
    """La foto que se guardó al cerrar: ya no se recalcula (decisión 21)."""
    consulta = (
        select(FotoDelCierre)
        .join(Cierre, Cierre.id == FotoDelCierre.cierre_id)
        .where(Cierre.ejercicio_id == ejercicio.id, Cierre.mes == mes)
    )
    filas = [
        FilaDeLaFoto(
            fila.cuenta, fila.area_id, fila.centro, fila.origen, fila.destino, fila.motivo,
            fila.presupuesto, fila.real,
        )
        for fila in sesion.scalars(consulta)
    ]
    return sorted(filas, key=_orden)


def _fila_guardada(cierre: Cierre, fila: FilaDeLaFoto) -> FotoDelCierre:
    return FotoDelCierre(
        empresa_id=cierre.empresa_id, cierre_id=cierre.id, cuenta=fila.cuenta,
        area_id=fila.area_id, centro=fila.centro, origen=fila.origen, destino=fila.destino,
        motivo=fila.motivo, presupuesto=fila.presupuesto, real=fila.real,
    )


def _resumen(cierre: Cierre, cerrado_por: str | None, filas: list[FilaDeLaFoto]) -> dict[str, Any]:
    """Cuántas filas guardó, con los avisos y los totales; la foto entera la da el GET."""
    foto = foto_a_json(cierre.mes, True, filas)
    return {
        "mes": cierre.mes, "cerrado_por": cerrado_por,
        "cerrado_en": cierre.cerrado_en.isoformat(), "filas": len(filas),
        "avisos": foto["avisos"], "totales": foto["totales"],
    }


def foto_a_json(mes: int, cerrado: bool, filas: list[FilaDeLaFoto]) -> dict[str, Any]:
    """Los avisos son las filas que se quedaron en el genérico con su motivo (12, 45 y 82)."""
    return {
        "mes": mes,
        "cerrado": cerrado,
        "filas": [_fila_a_json(fila) for fila in filas],
        "avisos": [_aviso_a_json(fila) for fila in filas if fila.motivo is not None],
        "totales": {
            "presupuesto": dinero_a_texto(sum((fila.presupuesto for fila in filas), CERO)),
            "real": dinero_a_texto(sum((fila.real for fila in filas), CERO)),
        },
    }


def _fila_a_json(fila: FilaDeLaFoto) -> dict[str, Any]:
    return {
        "cuenta": fila.cuenta, "area_id": str(fila.area_id), "centro": fila.centro,
        "origen": fila.origen, "destino": fila.destino, "motivo": fila.motivo,
        "presupuesto": dinero_a_texto(fila.presupuesto), "real": dinero_a_texto(fila.real),
    }


def _aviso_a_json(fila: FilaDeLaFoto) -> dict[str, Any]:
    return {
        "generico": fila.origen, "cuenta": fila.cuenta, "motivo": fila.motivo,
        "presupuesto": dinero_a_texto(fila.presupuesto), "real": dinero_a_texto(fila.real),
    }
