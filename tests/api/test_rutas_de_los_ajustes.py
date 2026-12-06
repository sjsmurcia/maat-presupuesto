"""Los ajustes del presupuesto aprobado: registrarlos y listarlos (decisiones 32 y 111 a 117)."""

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.errores import DATOS_INVALIDOS
from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
    sembrar_un_responsable_en_c,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
VENTAS = uuid.UUID("00000000-0000-0000-0000-0000000000c4")
SERVIDORES = uuid.UUID("00000000-0000-0000-0000-0000000000e1")  # 5204 de TI: 1000 al mes
CORREO = uuid.UUID("00000000-0000-0000-0000-0000000000e2")  # 5204 de Ventas: 500 al mes
CONTADO = uuid.UUID("00000000-0000-0000-0000-0000000000e3")  # 4101 de Ventas: un ingreso
IDS = {"c": EMPRESA_C, "ti": TI, "ven": VENTAS, "srv": SERVIDORES, "cor": CORREO, "con": CONTADO}
AJUSTES = f"/api/empresas/{EMPRESA_C}/ejercicios/2027/ajustes"
Movimiento = tuple[uuid.UUID, int, str]
TRASLADO_A_VENTAS: tuple[Movimiento, ...] = ((SERVIDORES, 3, "-300.00"), (CORREO, 3, "300.00"))


def _sembrar(motor: Engine) -> None:
    """El 2027 de la empresa C aprobado y con febrero cerrado: marzo es el mes abierto."""
    sentencias = (
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle)"
        " VALUES (:c, '4101', 'Ventas de contado', 'INGRESO', true)",
        "INSERT INTO areas (id, empresa_id, codigo, nombre)"
        " VALUES (:ti, :c, 'TI', 'Tecnología'), (:ven, :c, 'VEN', 'Ventas')",
        "INSERT INTO ejercicios (empresa_id, anio, estado, aprobado_en, ultimo_mes_cerrado)"
        " VALUES (:c, 2027, 'APROBADO', now(), 2)",
        "INSERT INTO lineas (id, empresa_id, ejercicio_id, cuenta, descripcion, area_id)"
        " SELECT l.id, :c, e.id, l.cuenta, l.descripcion, l.area FROM ejercicios e,"
        " (VALUES (CAST(:srv AS uuid), '5204', 'Servidores', CAST(:ti AS uuid)),"
        " (CAST(:cor AS uuid), '5204', 'Correo', CAST(:ven AS uuid)),"
        " (CAST(:con AS uuid), '4101', 'Contado', CAST(:ven AS uuid)))"
        " AS l(id, cuenta, descripcion, area) WHERE e.empresa_id = :c",
        "INSERT INTO montos (linea_id, mes, empresa_id, monto)"
        " SELECT l.id, mes, :c, CASE l.id WHEN :srv THEN 1000 WHEN :cor THEN 500 ELSE 8000 END"
        " FROM lineas l, generate_series(1, 12) AS mes WHERE l.empresa_id = :c",
    )
    for sentencia in sentencias:
        ejecutar_sql(motor, sentencia, **IDS)


@pytest.fixture
def con_el_presupuesto(cliente: TestClient, motor: Engine) -> TestClient:
    _sembrar(motor)
    return cliente


def registrar(
    cliente: TestClient, tipo: str, *movimientos: Movimiento, usuario: uuid.UUID = ANALISTA,
    motivo: str = "Más servidores para el cierre",
) -> Response:
    cuerpo = {
        "tipo": tipo, "motivo": motivo,
        "movimientos": [
            {"linea_id": str(linea), "mes": mes, "monto": monto} for linea, mes, monto in movimientos
        ],
    }
    return cliente.post(AJUSTES, json=cuerpo, headers=encabezado_de(usuario))


def contar_ajustes(motor: Engine) -> int:
    with motor.connect() as conexion:
        return conexion.scalar(text("SELECT count(*) FROM ajustes"))


def _sin_id_ni_fecha(ajuste: dict[str, Any]) -> dict[str, Any]:
    return {clave: valor for clave, valor in ajuste.items() if clave not in ("id", "registrado_en")}


def test_registrar_ajuste_traslado_queda_pendiente_con_sus_movimientos(
    con_el_presupuesto: TestClient,
) -> None:
    # Act: de los servidores de TI al correo de Ventas, en marzo (decisión 111)
    respuesta = registrar(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Assert
    assert respuesta.status_code == 201, respuesta.json()
    assert _sin_id_ni_fecha(respuesta.json()) == {
        "tipo": "TRASLADO", "estado": "PENDIENTE", "motivo": "Más servidores para el cierre",
        "anula_id": None, "registrado_por": "analista@ejemplo.edu",
        "aprobado_por": None, "aprobado_en": None,
        "rechazado_por": None, "rechazado_en": None, "motivo_del_rechazo": None,
        "movimientos": [
            {"linea_id": str(SERVIDORES), "mes": 3, "monto": "-300.00"},
            {"linea_id": str(CORREO), "mes": 3, "monto": "300.00"},
        ],
    }


@pytest.mark.parametrize(
    ("tipo", "movimientos", "mensaje"),
    [
        ("TRASLADO", ((SERVIDORES, 3, "-300.00"), (CORREO, 3, "200.00")), "suman cero"),
        ("AUMENTO", ((SERVIDORES, 2, "100.00"),), "El mes 2 no está abierto"),
        ("TRASLADO", ((CONTADO, 3, "-300.00"), (SERVIDORES, 3, "300.00")), "una sola naturaleza"),
        (
            "REBAJA", ((SERVIDORES, 3, "-1000.01"),),
            "5204 «Servidores» de TI quedaría en negativo en el mes 3",
        ),
        ("AUMENTO", (), "al menos un movimiento"),
    ],
)
def test_registrar_ajuste_que_el_dominio_rechaza_da_422_con_su_mensaje(
    con_el_presupuesto: TestClient, motor: Engine, tipo: str,
    movimientos: tuple[Movimiento, ...], mensaje: str,
) -> None:
    # Act
    respuesta = registrar(con_el_presupuesto, tipo, *movimientos)
    # Assert: la línea se nombra por su cuenta, descripción y responsable (decisión 35)
    assert respuesta.status_code == 422
    assert mensaje in respuesta.json()["mensaje"]
    assert contar_ajustes(motor) == 0


def test_registrar_ajuste_con_una_linea_que_no_es_del_ejercicio_da_422(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange
    ajena = uuid.UUID("00000000-0000-0000-0000-0000000000e9")
    # Act
    respuesta = registrar(con_el_presupuesto, "AUMENTO", (ajena, 3, "100.00"))
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": f"No existe la línea {ajena} en el ejercicio 2027"}


INACTIVAR_VENTAS = "UPDATE areas SET activa = false WHERE id = :ven"
INACTIVAR_TI = "UPDATE areas SET activa = false WHERE id = :ti"
INACTIVAR_5204 = "UPDATE cuentas SET activa = false WHERE empresa_id = :c AND codigo = '5204'"


@pytest.mark.parametrize(
    ("inactivar", "tipo", "movimientos", "mensaje"),
    [
        (
            INACTIVAR_VENTAS, "TRASLADO", TRASLADO_A_VENTAS,
            "5204 «Correo» de VEN puede dar, pero no recibir: el área VEN está inactiva",
        ),
        (
            INACTIVAR_5204, "AUMENTO", ((SERVIDORES, 3, "100.00"),),
            "5204 «Servidores» de TI puede dar, pero no recibir: la cuenta 5204 está inactiva",
        ),
    ],
)
def test_registrar_ajuste_que_le_da_a_una_linea_inactiva_da_422_y_nombra_lo_inactivo(
    con_el_presupuesto: TestClient, motor: Engine, inactivar: str, tipo: str,
    movimientos: tuple[Movimiento, ...], mensaje: str,
) -> None:
    # Arrange: lo inactivo no recibe nada nuevo (decisiones 58 y 120)
    ejecutar_sql(motor, inactivar, **IDS)
    # Act
    respuesta = registrar(con_el_presupuesto, tipo, *movimientos)
    # Assert
    assert respuesta.status_code == 422
    assert mensaje in respuesta.json()["mensaje"]


def test_registrar_ajuste_que_le_quita_a_una_linea_de_un_area_inactiva_queda_pendiente(
    con_el_presupuesto: TestClient, motor: Engine,
) -> None:
    # Arrange: Servidores es de TI, que da a Ventas (decisión 58)
    ejecutar_sql(motor, INACTIVAR_TI, **IDS)
    # Act
    respuesta = registrar(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Assert
    assert respuesta.status_code == 201, respuesta.json()


def test_registrar_ajuste_sin_motivo_da_422(con_el_presupuesto: TestClient) -> None:
    # Act: lleva motivo y fecha (decisión 32)
    respuesta = registrar(con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "1.00"), motivo="  ")
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": DATOS_INVALIDOS}


def test_registrar_ajuste_con_el_ejercicio_en_borrador_da_409(
    con_el_presupuesto: TestClient, motor: Engine
) -> None:
    # Arrange: antes de aprobar, lo que cambie se corrige en la captura (decisiones 31 y 59)
    ejecutar_sql(
        motor, "UPDATE ejercicios SET estado = 'BORRADOR', aprobado_en = NULL WHERE empresa_id = :c",
        c=EMPRESA_C,
    )
    # Act
    respuesta = registrar(con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "100.00"))
    # Assert
    assert respuesta.status_code == 409
    assert "no está aprobado" in respuesta.json()["mensaje"]


def test_registrar_ajuste_sin_presupuesto_ajustar_da_403(
    con_el_presupuesto: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable de un área solo consulta (decisión 52)
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = registrar(
        con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "100.00"), usuario=RESPONSABLE
    )
    # Assert
    assert respuesta.status_code == 403
    assert "presupuesto.ajustar" in respuesta.json()["mensaje"]


def test_listar_ajustes_los_trae_en_el_orden_en_que_se_registraron(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange
    primero = registrar(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS).json()
    segundo = registrar(con_el_presupuesto, "REBAJA", (CORREO, 4, "-50.00")).json()
    # Act
    respuesta = con_el_presupuesto.get(AJUSTES, headers=encabezado_de(ANALISTA))
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == [primero, segundo]


def test_listar_ajustes_sin_ajustar_ni_aprobar_da_403(
    con_el_presupuesto: TestClient, motor: Engine
) -> None:
    # Arrange: qué ve un responsable de los ajustes está por decidir
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = con_el_presupuesto.get(AJUSTES, headers=encabezado_de(RESPONSABLE))
    # Assert
    assert respuesta.status_code == 403
