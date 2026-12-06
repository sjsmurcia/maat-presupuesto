"""Los ajustes del presupuesto aprobado: se registran, otro usuario los aprueba o los rechaza,
y se anulan con el ajuste al revés. El borde arma los datos y el dominio decide (32 y 111 a 118).
"""

import uuid
from collections.abc import Iterable, Mapping
from datetime import datetime
from decimal import Decimal
from typing import Annotated, Any

from fastapi import APIRouter, Depends
from pydantic import BaseModel, StringConstraints
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.auth import UsuarioActual
from backend.db.modelos import Ajuste, Area, Cuenta, Ejercicio, Linea, MovimientoDeAjuste, Usuario
from backend.ejercicios import buscar_ejercicio
from backend.errores import ErrorDeLaApi
from backend.lineas import (
    CERO,
    Dinero,
    LineaPropuesta,
    dinero_a_texto,
    montos_por_linea,
    validar_linea,
)
from backend.permisos import requiere_permiso
from presupuesto.ajustes import Ajuste as AjusteDelDominio
from presupuesto.ajustes import (
    EstadoDelAjuste,
    LineaYMes,
    TipoDeAjuste,
    calcular_vigente,
    validar_ajuste,
)
from presupuesto.ajustes import MovimientoDeAjuste as MovimientoDelDominio
from presupuesto.cuentas import Naturaleza
from presupuesto.meses import MESES

PresupuestoAjustar = Annotated[Session, Depends(requiere_permiso("presupuesto.ajustar"))]
# Los ve quien los registra o los aprueba; el responsable ve los aprobados en la pantalla (118).
AjustesVer = Annotated[
    Session, Depends(requiere_permiso("presupuesto.ajustar", "presupuesto.aprobar"))
]
Motivo = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=500)]
ClaveDeLaLinea = Mapping[uuid.UUID, str]
LINEA_O_LINEA_NUEVA = "Cada movimiento va a una línea o propone una línea nueva, una de las dos"

rutas_de_los_ajustes = APIRouter(prefix="/empresas/{empresa_id}/ejercicios/{anio}/ajustes")


class MovimientoNuevo(BaseModel):
    linea_id: uuid.UUID | None = None
    linea_nueva: LineaPropuesta | None = None  # nace al aprobar el ajuste (decisión 114)
    mes: int
    monto: Dinero  # positivo sube y negativo baja


class AjusteNuevo(BaseModel):
    """Los movimientos y los meses los revisa el dominio, para que su mensaje llegue tal cual."""

    tipo: TipoDeAjuste
    motivo: Motivo
    movimientos: list[MovimientoNuevo]


@rutas_de_los_ajustes.get("")
def listar_ajustes(
    empresa_id: uuid.UUID, anio: int, sesion: AjustesVer
) -> list[dict[str, Any]]:
    """Todos los del ejercicio en el orden en que se registraron: nada se borra (115)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    consulta = select(Ajuste).where(Ajuste.ejercicio_id == ejercicio.id)
    guardados = list(sesion.scalars(consulta.order_by(Ajuste.registrado_en, Ajuste.id)))
    return ajustes_a_json(sesion, guardados)


@rutas_de_los_ajustes.post("", status_code=201)
def registrar_ajuste(
    empresa_id: uuid.UUID, anio: int, datos: AjusteNuevo, usuario: UsuarioActual,
    sesion: PresupuestoAjustar,
) -> dict[str, Any]:
    """Queda pendiente: el vigente cambia cuando otro usuario lo aprueba (decisión 116).

    Una línea nueva se valida como en la captura, pero no se crea hasta aprobar (114).
    """
    ejercicio = _ejercicio_aprobado(sesion, empresa_id, anio)
    _exigir_una_linea_por_movimiento(datos.movimientos)
    codigos = codigos_de_las_areas(sesion, ejercicio)
    propuestas = [pedido.linea_nueva for pedido in datos.movimientos if pedido.linea_nueva]
    nuevas = lineas_propuestas(sesion, ejercicio, propuestas, codigos)
    lineas = {**lineas_por_clave(sesion, ejercicio), **nuevas}
    claves = {linea.id: clave for clave, linea in lineas.items() if linea.id is not None}
    movimientos = tuple(
        MovimientoDelDominio(_clave(pedido, claves, codigos, anio), pedido.mes, pedido.monto)
        for pedido in datos.movimientos
    )
    nuevo = AjusteDelDominio(datos.tipo, movimientos)
    validar_contra_el_vigente(sesion, ejercicio, lineas, nuevo)
    return guardar_ajuste(sesion, ejercicio, nuevo, lineas, datos.motivo, usuario)


def _ejercicio_aprobado(sesion: Session, empresa_id: uuid.UUID, anio: int) -> Ejercicio:
    """Un ajuste se registra después de aprobar; antes, se corrige en la captura (31 y 59)."""
    ejercicio = buscar_ejercicio(sesion, empresa_id, anio)
    if ejercicio.estado != "APROBADO":
        raise ErrorDeLaApi(
            409, f"El presupuesto de {anio} no está aprobado: todavía se corrige en la captura"
        )
    return ejercicio


def _exigir_una_linea_por_movimiento(pedidos: Iterable[MovimientoNuevo]) -> None:
    if any((pedido.linea_id is None) == (pedido.linea_nueva is None) for pedido in pedidos):
        raise ErrorDeLaApi(422, LINEA_O_LINEA_NUEVA)


def _clave(
    pedido: MovimientoNuevo, claves: ClaveDeLaLinea, codigos: Mapping[uuid.UUID, str], anio: int
) -> str:
    if pedido.linea_nueva is not None:
        return clave_de_la_propuesta(pedido.linea_nueva, codigos)
    if pedido.linea_id not in claves:
        raise ErrorDeLaApi(422, f"No existe la línea {pedido.linea_id} en el ejercicio {anio}")
    return claves[pedido.linea_id]


def lineas_propuestas(
    sesion: Session, ejercicio: Ejercicio, propuestas: Iterable[LineaPropuesta],
    codigos: Mapping[uuid.UUID, str],
) -> dict[str, Linea]:
    """Las líneas nuevas, validadas como en la captura y todavía sin guardar (35, 58 y 114)."""
    nuevas: dict[str, Linea] = {}
    for propuesta in propuestas:
        validar_linea(sesion, ejercicio.empresa_id, ejercicio, propuesta)
        clave = clave_de_la_propuesta(propuesta, codigos)
        if clave in nuevas and nuevas[clave].generico != propuesta.generico:
            raise ErrorDeLaApi(422, f"La línea nueva {clave} viene con dos genéricos distintos")
        nuevas[clave] = Linea(
            empresa_id=ejercicio.empresa_id, ejercicio_id=ejercicio.id, cuenta=propuesta.cuenta,
            descripcion=propuesta.descripcion, area_id=propuesta.area_id,
            generico=propuesta.generico,
        )
    return nuevas


def codigos_de_las_areas(sesion: Session, ejercicio: Ejercicio) -> dict[uuid.UUID, str]:
    consulta = select(Area.id, Area.codigo).where(Area.empresa_id == ejercicio.empresa_id)
    return {area_id: codigo for area_id, codigo in sesion.execute(consulta)}


def clave_de_la_propuesta(propuesta: LineaPropuesta, codigos: Mapping[uuid.UUID, str]) -> str:
    return _clave_de_la_linea(propuesta.cuenta, propuesta.descripcion, codigos[propuesta.area_id])


def _clave_de_la_linea(cuenta: str, descripcion: str, codigo_del_area: str) -> str:
    return f"{cuenta} «{descripcion}» de {codigo_del_area}"


def lineas_por_clave(sesion: Session, ejercicio: Ejercicio) -> dict[str, Linea]:
    """Cada línea por su cuenta, descripción y responsable, que no se repiten (decisión 35).

    Es la clave que el dominio usa en sus mensajes, para que se lean en la pantalla.
    """
    consulta = (
        select(Linea, Area.codigo)
        .join(Area, Area.id == Linea.area_id)
        .where(Linea.ejercicio_id == ejercicio.id)
    )
    return {
        _clave_de_la_linea(linea.cuenta, linea.descripcion, codigo): linea
        for linea, codigo in sesion.execute(consulta)
    }


def calcular_el_vigente(
    sesion: Session, ejercicio: Ejercicio, lineas: Mapping[str, Linea]
) -> dict[LineaYMes, Decimal]:
    """Los montos de cada línea más los ajustes aprobados, por clave y mes (decisión 118)."""
    # una línea propuesta todavía no se guardó: no tiene id ni montos (decisión 114)
    claves = {linea.id: clave for clave, linea in lineas.items() if linea.id is not None}
    montos = montos_por_linea(sesion, list(claves))
    original = {
        (claves[linea_id], mes): monto
        for linea_id, por_mes in montos.items()
        for mes, monto in por_mes.items()
    }
    consulta = select(Ajuste).where(Ajuste.ejercicio_id == ejercicio.id)
    guardados = list(sesion.scalars(consulta))
    movimientos = movimientos_por_ajuste(sesion, [ajuste.id for ajuste in guardados])
    return calcular_vigente(
        original, [al_dominio(ajuste, movimientos[ajuste.id], claves) for ajuste in guardados]
    )


def vigente_por_linea(
    sesion: Session, ejercicio: Ejercicio, lineas: Mapping[str, Linea]
) -> dict[uuid.UUID, list[Decimal]]:
    """Los 12 meses del vigente de cada línea: lo usan el cierre y la pantalla (decisión 118)."""
    vigente = calcular_el_vigente(sesion, ejercicio, lineas)
    return {
        linea.id: [vigente.get((clave, mes), CERO) for mes in range(1, MESES + 1)]
        for clave, linea in lineas.items()
    }


def ajustes_aprobados_por_linea(
    sesion: Session, ejercicio: Ejercicio
) -> dict[uuid.UUID, list[dict[str, Any]]]:
    """Los movimientos aprobados de cada línea, con su ajuste y su motivo (decisión 118)."""
    consulta = (
        select(MovimientoDeAjuste, Ajuste)
        .join(Ajuste, Ajuste.id == MovimientoDeAjuste.ajuste_id)
        .where(Ajuste.ejercicio_id == ejercicio.id, Ajuste.estado == "APROBADO")
        .order_by(Ajuste.aprobado_en, Ajuste.id, MovimientoDeAjuste.orden)
    )
    por_linea: dict[uuid.UUID, list[dict[str, Any]]] = {}
    for movimiento, ajuste in sesion.execute(consulta):
        por_linea.setdefault(movimiento.linea_id, []).append({
            "ajuste_id": str(ajuste.id), "tipo": ajuste.tipo, "motivo": ajuste.motivo,
            "mes": movimiento.mes, "monto": dinero_a_texto(movimiento.monto),
        })
    return por_linea


def validar_contra_el_vigente(
    sesion: Session, ejercicio: Ejercicio, lineas: Mapping[str, Linea], ajuste: AjusteDelDominio
) -> None:
    """Con el vigente de hoy, los meses que siguen abiertos y lo que ya no recibe (32, 58 y 116)."""
    naturalezas, inactivas = _naturalezas_e_inactivas(sesion, ejercicio, lineas)
    vigente = calcular_el_vigente(sesion, ejercicio, lineas)
    try:
        validar_ajuste(ajuste, naturalezas, vigente, ejercicio.ultimo_mes_cerrado, inactivas)
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error


def _naturalezas_e_inactivas(
    sesion: Session, ejercicio: Ejercicio, lineas: Mapping[str, Linea]
) -> tuple[dict[str, Naturaleza], dict[str, str]]:
    """La naturaleza de cada línea y, si ya no recibe, lo que está inactivo (58 y 120)."""
    empresa_id = ejercicio.empresa_id
    cuentas = {
        cuenta.codigo: cuenta
        for cuenta in sesion.scalars(select(Cuenta).where(Cuenta.empresa_id == empresa_id))
    }
    areas = {
        area.id: area for area in sesion.scalars(select(Area).where(Area.empresa_id == empresa_id))
    }
    naturalezas = {
        clave: Naturaleza(cuentas[linea.cuenta].naturaleza) for clave, linea in lineas.items()
    }
    inactivas = {
        clave: inactivo
        for clave, linea in lineas.items()
        if (inactivo := _lo_inactivo(areas[linea.area_id], cuentas[linea.cuenta])) is not None
    }
    return naturalezas, inactivas


def _lo_inactivo(area: Area, cuenta: Cuenta) -> str | None:
    """El error nombra lo que está inactivo (decisión 120); si son los dos, el área."""
    if not area.activa:
        return f"el área {area.codigo}"
    if not cuenta.activa:
        return f"la cuenta {cuenta.codigo}"
    return None


def guardar_ajuste(
    sesion: Session, ejercicio: Ejercicio, nuevo: AjusteDelDominio, lineas: Mapping[str, Linea],
    motivo: str, usuario: uuid.UUID, anula_id: uuid.UUID | None = None,
) -> dict[str, Any]:
    """Un documento con sus movimientos en el orden en que vinieron (decisión 117)."""
    ajuste = Ajuste(
        empresa_id=ejercicio.empresa_id, ejercicio_id=ejercicio.id, tipo=nuevo.tipo,
        motivo=motivo, registrado_por=usuario, anula_id=anula_id,
    )
    sesion.add(ajuste)
    sesion.flush()
    sesion.add_all(
        MovimientoDeAjuste(
            ajuste_id=ajuste.id, orden=orden, empresa_id=ejercicio.empresa_id,
            linea_id=lineas[movimiento.linea].id, mes=movimiento.mes, monto=movimiento.monto,
            **_lo_que_propone(lineas[movimiento.linea]),
        )
        for orden, movimiento in enumerate(nuevo.movimientos, start=1)
    )
    sesion.flush()
    sesion.refresh(ajuste)  # el estado y la fecha de registro salen de la base
    return ajustes_a_json(sesion, [ajuste])[0]


def al_dominio(
    ajuste: Ajuste, movimientos: Iterable[MovimientoDeAjuste], claves: ClaveDeLaLinea
) -> AjusteDelDominio:
    convertidos = tuple(
        MovimientoDelDominio(_clave_guardada(movimiento, claves), movimiento.mes, movimiento.monto)
        for movimiento in movimientos
    )
    return AjusteDelDominio(TipoDeAjuste(ajuste.tipo), convertidos, EstadoDelAjuste(ajuste.estado))


def _lo_que_propone(linea: Linea) -> dict[str, Any]:
    """Una línea sin id es la que propone el movimiento: se guarda lo que la identifica (114)."""
    if linea.id is not None:
        return {}
    return {
        "cuenta": linea.cuenta, "descripcion": linea.descripcion, "area_id": linea.area_id,
        "generico": linea.generico,
    }


def _clave_guardada(movimiento: MovimientoDeAjuste, claves: ClaveDeLaLinea) -> str:
    """Sin línea, todavía la propone: solo uno aprobado tiene todas sus líneas (114)."""
    if movimiento.linea_id is None:
        return f"{movimiento.cuenta} «{movimiento.descripcion}» propuesta"
    return claves[movimiento.linea_id]


def movimientos_por_ajuste(
    sesion: Session, ids: list[uuid.UUID]
) -> dict[uuid.UUID, list[MovimientoDeAjuste]]:
    por_ajuste: dict[uuid.UUID, list[MovimientoDeAjuste]] = {ajuste_id: [] for ajuste_id in ids}
    consulta = select(MovimientoDeAjuste).where(MovimientoDeAjuste.ajuste_id.in_(ids))
    for movimiento in sesion.scalars(consulta.order_by(MovimientoDeAjuste.orden)):
        por_ajuste[movimiento.ajuste_id].append(movimiento)
    return por_ajuste


def ajustes_a_json(sesion: Session, ajustes: list[Ajuste]) -> list[dict[str, Any]]:
    """Con el email de quien lo registró, lo aprobó o lo rechazó, como el cierre."""
    ids = {
        usuario
        for ajuste in ajustes
        for usuario in (ajuste.registrado_por, ajuste.aprobado_por, ajuste.rechazado_por)
        if usuario is not None
    }
    consulta = select(Usuario.id, Usuario.email).where(Usuario.id.in_(ids))
    emails = {usuario_id: email for usuario_id, email in sesion.execute(consulta)}
    movimientos = movimientos_por_ajuste(sesion, [ajuste.id for ajuste in ajustes])
    return [_ajuste_a_json(ajuste, movimientos[ajuste.id], emails) for ajuste in ajustes]


def _ajuste_a_json(
    ajuste: Ajuste, movimientos: list[MovimientoDeAjuste], emails: Mapping[uuid.UUID, str]
) -> dict[str, Any]:
    return {
        "id": str(ajuste.id), "tipo": ajuste.tipo, "estado": ajuste.estado,
        "motivo": ajuste.motivo, "anula_id": str(ajuste.anula_id) if ajuste.anula_id else None,
        "registrado_por": emails[ajuste.registrado_por],
        "registrado_en": ajuste.registrado_en.isoformat(),
        "aprobado_por": _email(emails, ajuste.aprobado_por),
        "aprobado_en": _fecha(ajuste.aprobado_en),
        "rechazado_por": _email(emails, ajuste.rechazado_por),
        "rechazado_en": _fecha(ajuste.rechazado_en),
        "motivo_del_rechazo": ajuste.motivo_del_rechazo,
        "movimientos": [_movimiento_a_json(movimiento) for movimiento in movimientos],
    }


def _movimiento_a_json(movimiento: MovimientoDeAjuste) -> dict[str, Any]:
    """La línea nueva que propuso queda a la vista también después de crearse (decisión 114)."""
    propuesta = None
    if movimiento.cuenta is not None:
        propuesta = LineaPropuesta.model_validate(movimiento, from_attributes=True)
    return {
        "linea_id": _texto_o_null(movimiento.linea_id), "mes": movimiento.mes,
        "monto": dinero_a_texto(movimiento.monto),
        "linea_nueva": propuesta.model_dump(mode="json") if propuesta else None,
    }


def _texto_o_null(valor: uuid.UUID | None) -> str | None:
    return str(valor) if valor is not None else None


def _email(emails: Mapping[uuid.UUID, str], usuario: uuid.UUID | None) -> str | None:
    return emails[usuario] if usuario is not None else None


def _fecha(momento: datetime | None) -> str | None:
    return momento.isoformat() if momento is not None else None
