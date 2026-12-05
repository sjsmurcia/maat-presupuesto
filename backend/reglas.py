"""Las reglas de distribución: un genérico y una cuenta, por versiones (42, 43 y 79)."""

import uuid
from collections.abc import Callable, Iterable, Mapping, Sequence
from datetime import UTC, datetime
from decimal import Decimal
from typing import Any

from fastapi import APIRouter
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

import presupuesto.distribucion as distribucion
from backend.auth import UsuarioActual
from backend.bases import (
    ReglasEditar,
    ReglasVer,
    centros_activos,
    centros_por_base,
    centros_visibles,
    error_del_receptor,
    tiene_alguno_de,
)
from backend.db.modelos import (
    BaseDeReparto, Cuenta, DestinoDePedazo, Ejercicio, FijoDeRegla, PedazoDeRegla, Regla,
    Usuario,
)
from backend.ejercicios import buscar_ejercicio, exigir_mes_abierto
from backend.errores import ErrorDeLaApi
from backend.lineas import dinero_a_texto
from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import Naturaleza
from presupuesto.meses import MESES

# Los ingresos no se reparten: van a los CeBe (decisión 85).
SE_REPARTEN = frozenset({Naturaleza.GASTO, Naturaleza.COSTO})
UNO = Decimal(1)
UNO_DE_LOS_DOS = "Un pedazo va entero a un centro o se reparte por una base: uno de los dos"

rutas_de_las_reglas = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/reglas")


class FijoNuevo(BaseModel):
    centro: str = Field(min_length=1, max_length=30)
    monto: Decimal = Field(max_digits=14)  # los 2 decimales los revisa el dominio


class PedazoNuevo(BaseModel):
    """Entero a un centro, o por una base: toda o algunos destinos (decisiones 43 y 80)."""

    porcentaje: Decimal
    centro: str | None = Field(default=None, min_length=1, max_length=30)
    base_id: uuid.UUID | None = None
    toda_la_base: bool = False
    destinos: list[str] = []


class ReglaNueva(BaseModel):
    generico: str = Field(min_length=1, max_length=30)
    cuenta: str = Field(min_length=1, max_length=30)
    mes_desde: int = Field(ge=1, le=MESES)
    fijos: list[FijoNuevo] = []
    pedazos: list[PedazoNuevo]


@rutas_de_las_reglas.get("")
def listar_reglas(
    empresa_id: uuid.UUID, anio: int, usuario: UsuarioActual, sesion: ReglasVer
) -> list[dict[str, Any]]:
    """Por genérico, cuenta y mes; en el mismo mes, la vigente primero (decisión 79).

    Cada uno ve las que le reparten a sus centros, completas, para que entienda su parte (87).
    """
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    consulta = (
        select(Regla, Usuario.email)
        .join(Usuario, Usuario.id == Regla.creada_por)
        .where(Regla.ejercicio_id == ejercicio.id)
        .order_by(Regla.generico, Regla.cuenta, Regla.mes_desde, Regla.creada_en.desc())
    )
    filas = sesion.execute(consulta).all()
    fijos, pedazos, destinos = _partes(sesion, [regla.id for regla, _ in filas])
    visibles = centros_visibles(sesion, usuario, empresa_id)
    por_base = centros_por_base(sesion, ejercicio)
    reglas: list[dict[str, Any]] = []
    for regla, email in filas:
        sus_fijos, sus_pedazos = fijos.get(regla.id, []), pedazos.get(regla.id, [])
        reciben = _centros_que_reciben(sus_fijos, sus_pedazos, destinos, por_base)
        if tiene_alguno_de(reciben, visibles):
            reglas.append(regla_a_json(regla, email, sus_fijos, sus_pedazos, destinos))
    return reglas


def _centros_que_reciben(
    fijos: list[FijoDeRegla], pedazos: list[PedazoDeRegla],
    destinos: Mapping[uuid.UUID, list[str]], por_base: Mapping[uuid.UUID, set[str]],
) -> set[str]:
    """Con toda la base reciben los que aparecen en sus versiones vigentes (decisión 93)."""
    centros = {fijo.centro for fijo in fijos}
    for pedazo in pedazos:
        centros.update(destinos.get(pedazo.id, []))
        if pedazo.centro is not None:
            centros.add(pedazo.centro)
        if pedazo.toda_la_base and pedazo.base_id is not None:
            centros.update(por_base.get(pedazo.base_id, set()))
    return centros


def _partes(sesion: Session, ids: list[uuid.UUID]) -> tuple[
    dict[uuid.UUID, list[FijoDeRegla]], dict[uuid.UUID, list[PedazoDeRegla]],
    dict[uuid.UUID, list[str]],
]:
    """Los fijos y los pedazos de cada regla, y los destinos de cada pedazo."""
    fijos = sesion.scalars(select(FijoDeRegla).where(FijoDeRegla.regla_id.in_(ids)))
    pedazos = list(sesion.scalars(select(PedazoDeRegla).where(PedazoDeRegla.regla_id.in_(ids))))
    consulta = (
        select(DestinoDePedazo)
        .where(DestinoDePedazo.pedazo_id.in_([pedazo.id for pedazo in pedazos]))
        .order_by(DestinoDePedazo.centro)
    )
    destinos: dict[uuid.UUID, list[str]] = {}
    for destino in sesion.scalars(consulta):
        destinos.setdefault(destino.pedazo_id, []).append(destino.centro)
    por_regla = _agrupar(pedazos, lambda pedazo: pedazo.regla_id)
    return _agrupar(fijos, lambda fijo: fijo.regla_id), por_regla, destinos


def _agrupar[T](filas: Iterable[T], llave: Callable[[T], uuid.UUID]) -> dict[uuid.UUID, list[T]]:
    grupos: dict[uuid.UUID, list[T]] = {}
    for fila in filas:
        grupos.setdefault(llave(fila), []).append(fila)
    return grupos


@rutas_de_las_reglas.post("", status_code=201)
def crear_regla(
    empresa_id: uuid.UUID, anio: int, datos: ReglaNueva, usuario: UsuarioActual,
    sesion: ReglasEditar,
) -> dict[str, Any]:
    """Una versión nueva desde un mes; no toca las de los meses siguientes (decisión 84)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    exigir_mes_abierto(ejercicio, datos.mes_desde)
    for pedazo in datos.pedazos:
        _validar_forma(pedazo)
    _validar_referencias(sesion, empresa_id, datos)
    _validar_estructura(datos)
    regla, fijos, pedazos, destinos = _guardar_regla(sesion, ejercicio, datos, usuario)
    email = sesion.scalar(select(Usuario.email).where(Usuario.id == usuario))
    return regla_a_json(regla, email, fijos, pedazos, destinos)


def _validar_forma(pedazo: PedazoNuevo) -> None:
    if (pedazo.centro is None) == (pedazo.base_id is None):
        raise ErrorDeLaApi(422, UNO_DE_LOS_DOS)
    if pedazo.centro is not None and (pedazo.toda_la_base or pedazo.destinos):
        raise ErrorDeLaApi(422, UNO_DE_LOS_DOS)
    if pedazo.base_id is not None and pedazo.toda_la_base and pedazo.destinos:
        raise ErrorDeLaApi(422, "Un pedazo con toda la base no lleva destinos")
    if pedazo.base_id is not None and not pedazo.toda_la_base and not pedazo.destinos:
        mensaje = "Un pedazo con algunos destinos de la base necesita al menos uno"
        raise ErrorDeLaApi(422, mensaje)


def _validar_referencias(sesion: Session, empresa_id: uuid.UUID, datos: ReglaNueva) -> None:
    """El genérico, la cuenta y los centros que reciben, con el catálogo de hoy (decisión 86)."""
    centros = centros_activos(sesion, empresa_id)
    if centros.get(datos.generico) != TipoCeco.GENERICO:  # decisión 12
        mensaje = f"El centro {datos.generico} no es un genérico activo de esta empresa"
        raise ErrorDeLaApi(422, mensaje)
    _validar_cuenta(sesion, empresa_id, datos.cuenta)
    for base_id in {p.base_id for p in datos.pedazos if p.base_id is not None}:
        base = sesion.get(BaseDeReparto, base_id)
        if base is None or base.empresa_id != empresa_id:
            raise ErrorDeLaApi(422, f"No existe la base {base_id}")
    for codigo in _receptores(datos):
        error = error_del_receptor(codigo, centros)
        if error is not None:
            raise ErrorDeLaApi(422, error)


def _receptores(datos: ReglaNueva) -> list[str]:
    """Los centros que reciben: los fijos, los pedazos enteros y los destinos elegidos."""
    receptores = [fijo.centro for fijo in datos.fijos]
    for pedazo in datos.pedazos:
        receptores += [pedazo.centro] if pedazo.centro is not None else pedazo.destinos
    return receptores


def _validar_cuenta(sesion: Session, empresa_id: uuid.UUID, codigo: str) -> None:
    cuenta = sesion.get(Cuenta, (empresa_id, codigo))
    if cuenta is None:
        raise ErrorDeLaApi(422, f"La cuenta {codigo} no está en el catálogo")
    if not (cuenta.es_detalle and cuenta.activa and cuenta.naturaleza in SE_REPARTEN):
        mensaje = "no se reparte: tiene que ser de gasto o de costo, de detalle y activa"
        raise ErrorDeLaApi(422, f"La cuenta {codigo} {mensaje}")


def _validar_estructura(datos: ReglaNueva) -> None:
    """La revisa el dominio, igual que al repartir: la regla vive en un solo lugar."""
    regla = distribucion.Regla(
        pedazos=tuple(
            distribucion.Pedazo(p.porcentaje, _receptores_del_dominio(p)) for p in datos.pedazos
        ),
        fijos=tuple(distribucion.MontoFijo(fijo.centro, fijo.monto) for fijo in datos.fijos),
    )
    try:
        distribucion.validar_regla(regla)
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error


def _receptores_del_dominio(pedazo: PedazoNuevo) -> tuple[distribucion.Receptor, ...]:
    """Cada receptor vale 1: los valores de la base salen de ella al cierre (decisión 44).

    Con toda la base, la base cuenta como un receptor, porque sus destinos pueden cambiar (80).
    """
    if pedazo.centro is not None:
        codigos = [pedazo.centro]
    elif pedazo.toda_la_base:
        codigos = [str(pedazo.base_id)]
    else:
        codigos = pedazo.destinos
    return tuple(distribucion.Receptor(codigo, UNO) for codigo in codigos)


def _guardar_regla(
    sesion: Session, ejercicio: Ejercicio, datos: ReglaNueva, usuario: uuid.UUID
) -> tuple[Regla, list[FijoDeRegla], list[PedazoDeRegla], dict[uuid.UUID, list[str]]]:
    _reemplazar_la_vigente(sesion, ejercicio, datos)
    regla = Regla(
        empresa_id=ejercicio.empresa_id, ejercicio_id=ejercicio.id, generico=datos.generico,
        cuenta=datos.cuenta, mes_desde=datos.mes_desde, creada_por=usuario,
    )
    sesion.add(regla)
    sesion.flush()
    fijos = [
        FijoDeRegla(regla_id=regla.id, centro=f.centro, empresa_id=regla.empresa_id, monto=f.monto)
        for f in datos.fijos
    ]
    sesion.add_all(fijos)
    pedazos, destinos = _guardar_pedazos(sesion, regla, datos.pedazos)
    sesion.refresh(regla)  # la fecha de creación sale de la base
    return regla, fijos, pedazos, destinos


def _guardar_pedazos(
    sesion: Session, regla: Regla, nuevos: Sequence[PedazoNuevo]
) -> tuple[list[PedazoDeRegla], dict[uuid.UUID, list[str]]]:
    pedazos = [
        PedazoDeRegla(
            empresa_id=regla.empresa_id, regla_id=regla.id, orden=orden,
            porcentaje=nuevo.porcentaje, centro=nuevo.centro, base_id=nuevo.base_id,
            toda_la_base=nuevo.toda_la_base if nuevo.base_id is not None else None,
        )
        for orden, nuevo in enumerate(nuevos, start=1)
    ]
    sesion.add_all(pedazos)
    sesion.flush()
    destinos = {pedazo.id: sorted(nuevo.destinos) for pedazo, nuevo in zip(pedazos, nuevos)}
    sesion.add_all(
        DestinoDePedazo(pedazo_id=pedazo_id, centro=centro, empresa_id=regla.empresa_id)
        for pedazo_id, centros in destinos.items()
        for centro in centros
    )
    sesion.flush()
    return pedazos, destinos


def _reemplazar_la_vigente(sesion: Session, ejercicio: Ejercicio, datos: ReglaNueva) -> None:
    """La base deja una sola vigente por mes: la anterior se marca antes de crear la nueva."""
    vigente = sesion.scalar(
        select(Regla).where(
            Regla.ejercicio_id == ejercicio.id, Regla.generico == datos.generico,
            Regla.cuenta == datos.cuenta, Regla.mes_desde == datos.mes_desde,
            Regla.reemplazada_en.is_(None),
        )
    )
    if vigente is not None:
        vigente.reemplazada_en = datetime.now(UTC)
        sesion.flush()


def regla_a_json(
    regla: Regla, creada_por: str | None, fijos: Sequence[FijoDeRegla],
    pedazos: Sequence[PedazoDeRegla], destinos: Mapping[uuid.UUID, list[str]],
) -> dict[str, Any]:
    reemplazada = regla.reemplazada_en
    return {
        "id": str(regla.id),
        "generico": regla.generico,
        "cuenta": regla.cuenta,
        "mes_desde": regla.mes_desde,
        "creada_por": creada_por,
        "creada_en": regla.creada_en.isoformat(),
        "reemplazada_en": reemplazada.isoformat() if reemplazada is not None else None,
        "fijos": [
            {"centro": fijo.centro, "monto": dinero_a_texto(fijo.monto)}
            for fijo in sorted(fijos, key=lambda fijo: fijo.centro)
        ],
        "pedazos": [
            _pedazo_a_json(pedazo, destinos.get(pedazo.id, []))
            for pedazo in sorted(pedazos, key=lambda pedazo: pedazo.orden)
        ],
    }


def _pedazo_a_json(pedazo: PedazoDeRegla, destinos: list[str]) -> dict[str, Any]:
    """Como llegó: el centro, o la base con toda la base o sus destinos."""
    porcentaje = f"{pedazo.porcentaje:f}"
    if pedazo.centro is not None:
        return {"porcentaje": porcentaje, "centro": pedazo.centro}
    return {
        "porcentaje": porcentaje, "base_id": str(pedazo.base_id),
        "toda_la_base": pedazo.toda_la_base, "destinos": destinos,
    }
