"""Las reglas de distribución: un genérico y una cuenta, por versiones (42, 43 y 79)."""

import uuid
from collections.abc import Sequence
from datetime import UTC, datetime
from decimal import Decimal
from typing import Any

from fastapi import APIRouter
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

import presupuesto.distribucion as distribucion
from backend.auth import UsuarioActual
from backend.bases import ReglasEditar, centros_activos, error_del_receptor
from backend.db.modelos import Cuenta, Ejercicio, FijoDeRegla, PedazoDeRegla, Regla, Usuario
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import dinero_a_texto
from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import Naturaleza
from presupuesto.meses import MESES

# Los ingresos no se reparten: van a los CeBe (decisión 85).
SE_REPARTEN = frozenset({Naturaleza.GASTO, Naturaleza.COSTO})
UNO = Decimal(1)

rutas_de_las_reglas = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/reglas")


class FijoNuevo(BaseModel):
    centro: str = Field(min_length=1, max_length=30)
    monto: Decimal = Field(max_digits=14)  # los 2 decimales los revisa el dominio


class PedazoNuevo(BaseModel):
    porcentaje: Decimal
    centro: str = Field(min_length=1, max_length=30)


class ReglaNueva(BaseModel):
    generico: str = Field(min_length=1, max_length=30)
    cuenta: str = Field(min_length=1, max_length=30)
    mes_desde: int = Field(ge=1, le=MESES)
    fijos: list[FijoNuevo] = []
    pedazos: list[PedazoNuevo]


@rutas_de_las_reglas.post("", status_code=201)
def crear_regla(
    empresa_id: uuid.UUID, anio: int, datos: ReglaNueva, usuario: UsuarioActual,
    sesion: ReglasEditar,
) -> dict[str, Any]:
    """Una versión nueva desde un mes; no toca las de los meses siguientes (decisión 84)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    _validar_referencias(sesion, empresa_id, datos)
    _validar_estructura(datos)
    regla, fijos, pedazos = _guardar_regla(sesion, ejercicio, datos, usuario)
    email = sesion.scalar(select(Usuario.email).where(Usuario.id == usuario))
    return regla_a_json(regla, email, fijos, pedazos)


def _validar_referencias(sesion: Session, empresa_id: uuid.UUID, datos: ReglaNueva) -> None:
    """El genérico, la cuenta y los centros que reciben, con el catálogo de hoy (decisión 86)."""
    centros = centros_activos(sesion, empresa_id)
    if centros.get(datos.generico) != TipoCeco.GENERICO:  # decisión 12
        mensaje = f"El centro {datos.generico} no es un genérico activo de esta empresa"
        raise ErrorDeLaApi(422, mensaje)
    _validar_cuenta(sesion, empresa_id, datos.cuenta)
    receptores = [fijo.centro for fijo in datos.fijos] + [p.centro for p in datos.pedazos]
    for codigo in receptores:
        error = error_del_receptor(codigo, centros)
        if error is not None:
            raise ErrorDeLaApi(422, error)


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
            distribucion.Pedazo(p.porcentaje, (distribucion.Receptor(p.centro, UNO),))
            for p in datos.pedazos
        ),
        fijos=tuple(distribucion.MontoFijo(fijo.centro, fijo.monto) for fijo in datos.fijos),
    )
    try:
        distribucion.validar_regla(regla)
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error


def _guardar_regla(
    sesion: Session, ejercicio: Ejercicio, datos: ReglaNueva, usuario: uuid.UUID
) -> tuple[Regla, list[FijoDeRegla], list[PedazoDeRegla]]:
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
    pedazos = [
        PedazoDeRegla(
            empresa_id=regla.empresa_id, regla_id=regla.id, orden=orden,
            porcentaje=pedazo.porcentaje, centro=pedazo.centro,
        )
        for orden, pedazo in enumerate(datos.pedazos, start=1)
    ]
    sesion.add_all([*fijos, *pedazos])
    sesion.flush()
    sesion.refresh(regla)  # la fecha de creación sale de la base
    return regla, fijos, pedazos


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
    pedazos: Sequence[PedazoDeRegla],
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
            {"porcentaje": f"{pedazo.porcentaje:f}", "centro": pedazo.centro}
            for pedazo in sorted(pedazos, key=lambda pedazo: pedazo.orden)
        ],
    }
