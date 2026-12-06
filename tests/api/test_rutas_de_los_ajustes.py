"""Los ajustes del presupuesto aprobado: registrarlos, revisarlos, anularlos y su vigente.

Decisiones 32 y 111 a 118.
"""

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.ajustes import LINEA_O_LINEA_NUEVA
from backend.errores import DATOS_INVALIDOS
from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    RESPONSABLE,
    SEGUNDO_ANALISTA,
    cerrar_hasta,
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
            {"linea_id": str(linea), "mes": mes, "monto": monto}
            for linea, mes, monto in movimientos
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
            {"linea_id": str(SERVIDORES), "mes": 3, "monto": "-300.00", "linea_nueva": None},
            {"linea_id": str(CORREO), "mes": 3, "monto": "300.00", "linea_nueva": None},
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
        motor,
        "UPDATE ejercicios SET estado = 'BORRADOR', aprobado_en = NULL WHERE empresa_id = :c",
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


def revisar(
    cliente: TestClient, accion: str, ajuste_id: str, usuario: uuid.UUID = SEGUNDO_ANALISTA,
    motivo: str = "No hay fondos este trimestre",
) -> Response:
    """Aprueba, rechaza o anula; el motivo es del rechazo o de la anulación."""
    return cliente.post(
        f"{AJUSTES}/{ajuste_id}/{accion}", json={"motivo": motivo}, headers=encabezado_de(usuario)
    )


def registrado(cliente: TestClient, tipo: str, *movimientos: Movimiento) -> str:
    respuesta = registrar(cliente, tipo, *movimientos)
    assert respuesta.status_code == 201, respuesta.json()
    return respuesta.json()["id"]


def aprobado(cliente: TestClient, tipo: str, *movimientos: Movimiento) -> str:
    ajuste_id = registrado(cliente, tipo, *movimientos)
    respuesta = revisar(cliente, "aprobar", ajuste_id)
    assert respuesta.status_code == 200, respuesta.json()
    return ajuste_id


@pytest.mark.parametrize(
    ("accion", "fecha", "esperado"),
    [
        ("aprobar", "aprobado_en", {"estado": "APROBADO", "aprobado_por": "segundo@ejemplo.edu"}),
        (
            "rechazar", "rechazado_en",
            {
                "estado": "RECHAZADO", "rechazado_por": "segundo@ejemplo.edu",
                "motivo_del_rechazo": "No hay fondos este trimestre",
            },
        ),
    ],
)
def test_revisar_ajuste_por_otro_analista_guarda_quien_y_cuando(
    con_el_presupuesto: TestClient, accion: str, fecha: str, esperado: dict[str, str]
) -> None:
    # Arrange
    ajuste_id = registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    respuesta = revisar(con_el_presupuesto, accion, ajuste_id)
    # Assert: cuatro ojos (decisión 116)
    assert respuesta.status_code == 200, respuesta.json()
    revisado = respuesta.json()
    assert {clave: revisado[clave] for clave in esperado} == esperado
    assert revisado[fecha] is not None


@pytest.mark.parametrize("accion", ["aprobar", "rechazar"])
def test_revisar_ajuste_que_registro_el_mismo_da_403(
    con_el_presupuesto: TestClient, accion: str
) -> None:
    # Arrange
    ajuste_id = registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    respuesta = revisar(con_el_presupuesto, accion, ajuste_id, usuario=ANALISTA)
    # Assert
    assert respuesta.status_code == 403
    assert "no lo puede aprobar ni rechazar" in respuesta.json()["mensaje"]


@pytest.mark.parametrize("accion", ["aprobar", "rechazar"])
def test_revisar_ajuste_que_ya_no_esta_pendiente_da_409(
    con_el_presupuesto: TestClient, accion: str
) -> None:
    # Arrange
    ajuste_id = aprobado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    respuesta = revisar(con_el_presupuesto, accion, ajuste_id)
    # Assert
    assert respuesta.status_code == 409
    assert "ya está aprobado" in respuesta.json()["mensaje"]


@pytest.mark.parametrize("accion", ["aprobar", "rechazar", "anular"])
def test_revisar_o_anular_un_ajuste_que_no_existe_da_404(
    con_el_presupuesto: TestClient, accion: str
) -> None:
    # Arrange
    ajeno = uuid.UUID("00000000-0000-0000-0000-0000000000f9")
    # Act
    respuesta = revisar(con_el_presupuesto, accion, str(ajeno), usuario=ANALISTA)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el ajuste {ajeno} en el ejercicio 2027"}


@pytest.mark.parametrize(
    ("accion", "permiso"),
    [("aprobar", "presupuesto.aprobar"), ("rechazar", "presupuesto.aprobar"),
     ("anular", "presupuesto.ajustar")],
)
def test_revisar_o_anular_sin_el_permiso_da_403(
    con_el_presupuesto: TestClient, motor: Engine, accion: str, permiso: str
) -> None:
    # Arrange
    ajuste_id = registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = revisar(con_el_presupuesto, accion, ajuste_id, usuario=RESPONSABLE)
    # Assert
    assert respuesta.status_code == 403
    assert permiso in respuesta.json()["mensaje"]


def test_aprobar_ajuste_revisa_otra_vez_el_vigente_de_ese_dia(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange: cada rebaja cabe sola en los 1000 de marzo, pero no las dos
    primera = registrado(con_el_presupuesto, "REBAJA", (SERVIDORES, 3, "-600.00"))
    segunda = registrado(con_el_presupuesto, "REBAJA", (SERVIDORES, 3, "-600.00"))
    assert revisar(con_el_presupuesto, "aprobar", primera).status_code == 200
    # Act
    respuesta = revisar(con_el_presupuesto, "aprobar", segunda)
    # Assert
    assert respuesta.status_code == 422
    assert "quedaría en negativo en el mes 3" in respuesta.json()["mensaje"]


def test_aprobar_ajuste_de_un_mes_que_ya_se_cerro_da_422(
    con_el_presupuesto: TestClient, motor: Engine
) -> None:
    # Arrange: se registró con marzo abierto, y marzo se cerró antes de aprobarlo
    ajuste_id = registrado(con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "100.00"))
    cerrar_hasta(motor, 3)
    # Act
    respuesta = revisar(con_el_presupuesto, "aprobar", ajuste_id)
    # Assert
    assert respuesta.status_code == 422
    assert "El mes 3 no está abierto" in respuesta.json()["mensaje"]


def test_rechazar_ajuste_sin_motivo_da_422(con_el_presupuesto: TestClient) -> None:
    # Arrange
    ajuste_id = registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act: el rechazo lleva su motivo (decisión 116)
    respuesta = revisar(con_el_presupuesto, "rechazar", ajuste_id, motivo=" ")
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": DATOS_INVALIDOS}


def test_registrar_ajuste_con_un_aumento_aprobado_cuenta_contra_el_vigente(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange: con el aumento, marzo tiene 1500 y la rebaja lo deja en cero (decisión 112)
    aprobado(con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "500.00"))
    # Act
    respuesta = registrar(con_el_presupuesto, "REBAJA", (SERVIDORES, 3, "-1500.00"))
    # Assert
    assert respuesta.status_code == 201, respuesta.json()


def test_registrar_ajuste_con_un_aumento_pendiente_no_lo_cuenta_en_el_vigente(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange: solo el aprobado cambia el vigente (decisión 116)
    registrado(con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "500.00"))
    # Act
    respuesta = registrar(con_el_presupuesto, "REBAJA", (SERVIDORES, 3, "-1500.00"))
    # Assert
    assert respuesta.status_code == 422
    assert "quedaría en negativo en el mes 3" in respuesta.json()["mensaje"]


def test_anular_ajuste_aprobado_registra_el_ajuste_al_reves_pendiente_y_ligado(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange
    ajuste_id = aprobado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    respuesta = revisar(
        con_el_presupuesto, "anular", ajuste_id, usuario=ANALISTA, motivo="Se registró dos veces"
    )
    # Assert: pasa por la misma aprobación (decisiones 115 y 116)
    assert respuesta.status_code == 201, respuesta.json()
    al_reves = respuesta.json()
    assert (al_reves["tipo"], al_reves["estado"], al_reves["anula_id"], al_reves["motivo"]) == (
        "TRASLADO", "PENDIENTE", ajuste_id, "Se registró dos veces",
    )
    assert al_reves["movimientos"] == [
        {"linea_id": str(SERVIDORES), "mes": 3, "monto": "300.00", "linea_nueva": None},
        {"linea_id": str(CORREO), "mes": 3, "monto": "-300.00", "linea_nueva": None},
    ]


def test_anular_ajuste_pendiente_da_409(con_el_presupuesto: TestClient) -> None:
    # Arrange: solo el aprobado cambió el vigente (decisión 116)
    ajuste_id = registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    respuesta = revisar(con_el_presupuesto, "anular", ajuste_id, usuario=ANALISTA)
    # Assert
    assert respuesta.status_code == 409
    assert "Solo se anula un ajuste aprobado" in respuesta.json()["mensaje"]


def test_anular_ajuste_rechazado_da_409(con_el_presupuesto: TestClient) -> None:
    # Arrange
    ajuste_id = registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    revisar(con_el_presupuesto, "rechazar", ajuste_id)
    # Act
    respuesta = revisar(con_el_presupuesto, "anular", ajuste_id, usuario=ANALISTA)
    # Assert
    assert respuesta.status_code == 409
    assert "Solo se anula un ajuste aprobado" in respuesta.json()["mensaje"]


def test_anular_ajuste_que_ya_tiene_su_anulacion_da_409(con_el_presupuesto: TestClient) -> None:
    # Arrange: la primera anulación sigue pendiente
    ajuste_id = aprobado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    revisar(con_el_presupuesto, "anular", ajuste_id, usuario=ANALISTA)
    # Act
    respuesta = revisar(con_el_presupuesto, "anular", ajuste_id, usuario=ANALISTA)
    # Assert: se anula una vez (decisión 115)
    assert respuesta.status_code == 409
    assert "ya tiene una anulación" in respuesta.json()["mensaje"]


def test_anular_ajuste_que_dejaria_una_linea_en_negativo_da_422(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange: después del aumento, una rebaja dejó marzo en cero
    aumento = aprobado(con_el_presupuesto, "AUMENTO", (SERVIDORES, 3, "500.00"))
    aprobado(con_el_presupuesto, "REBAJA", (SERVIDORES, 3, "-1500.00"))
    # Act
    respuesta = revisar(con_el_presupuesto, "anular", aumento, usuario=ANALISTA)
    # Assert
    assert respuesta.status_code == 422
    assert "quedaría en negativo en el mes 3" in respuesta.json()["mensaje"]


NUBE = uuid.UUID("00000000-0000-0000-0000-0000000000e4")  # 5204 compartido de TI: 2000 al mes
PRESUPUESTO = f"/api/empresas/{EMPRESA_C}/ejercicios/2027/presupuesto"
CIERRE_DE_MARZO = f"/api/empresas/{EMPRESA_C}/ejercicios/2027/meses/3/cierre"


def _linea_de_la_vista(cliente: TestClient, linea: uuid.UUID) -> dict[str, Any]:
    respuesta = cliente.get(PRESUPUESTO, headers=encabezado_de(ANALISTA))
    assert respuesta.status_code == 200, respuesta.json()
    return next(fila for fila in respuesta.json()["lineas"] if fila["id"] == str(linea))


def _filas_de_marzo(cliente: TestClient) -> set[tuple[str | None, ...]]:
    """La foto suma sus filas iguales: ninguna se repite."""
    respuesta = cliente.get(CIERRE_DE_MARZO, headers=encabezado_de(ANALISTA))
    assert respuesta.status_code == 200, respuesta.json()
    return {
        (fila["cuenta"], fila["area_id"], fila["centro"], fila["destino"], fila["presupuesto"])
        for fila in respuesta.json()["filas"]
    }


def _sembrar_la_nube(motor: Engine) -> None:
    """Una línea de gasto compartido en el genérico CC-1920, que no tiene regla."""
    sentencias = (
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id)"
        " VALUES (:c, 'CC-1920', 'Nube', 'GENERICO', :ti)",
        "INSERT INTO lineas (id, empresa_id, ejercicio_id, cuenta, descripcion, area_id, generico)"
        " SELECT :nube, :c, id, '5204', 'Nube', :ti, 'CC-1920'"
        " FROM ejercicios WHERE empresa_id = :c",
        "INSERT INTO montos (linea_id, mes, empresa_id, monto)"
        " SELECT :nube, mes, :c, 2000 FROM generate_series(1, 12) AS mes",
    )
    for sentencia in sentencias:
        ejecutar_sql(motor, sentencia, c=EMPRESA_C, ti=TI, nube=NUBE)


def test_ver_presupuesto_cada_linea_trae_su_original_sus_ajustes_aprobados_y_su_vigente(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange
    ajuste_id = aprobado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    servidores = _linea_de_la_vista(con_el_presupuesto, SERVIDORES)
    # Assert: el original no cambia y el vigente le suma lo aprobado (decisión 118)
    assert (servidores["montos"], servidores["total"]) == (["1000.00"] * 12, "12000.00")
    assert servidores["ajustes"] == [
        {
            "ajuste_id": ajuste_id, "tipo": "TRASLADO", "motivo": "Más servidores para el cierre",
            "mes": 3, "monto": "-300.00",
        },
    ]
    vigente = servidores["vigente"]
    assert (vigente["montos"], vigente["total"]) == (
        ["1000.00"] * 2 + ["700.00"] + ["1000.00"] * 9, "11700.00",
    )


def test_ver_presupuesto_un_ajuste_pendiente_no_sale_ni_cambia_el_vigente(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange: solo el aprobado cambia el vigente (decisión 116)
    registrado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    correo = _linea_de_la_vista(con_el_presupuesto, CORREO)
    # Assert
    assert (correo["ajustes"], correo["vigente"]["montos"]) == ([], ["500.00"] * 12)


def test_ver_cierre_del_mes_abierto_calcula_lo_directo_con_el_vigente(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange
    aprobado(con_el_presupuesto, "TRASLADO", *TRASLADO_A_VENTAS)
    # Act
    filas = _filas_de_marzo(con_el_presupuesto)
    # Assert: el mes abierto se calcula con el vigente (decisión 118)
    assert filas == {
        ("4101", str(VENTAS), None, "DIRECTO", "8000.00"),
        ("5204", str(TI), None, "DIRECTO", "700.00"),
        ("5204", str(VENTAS), None, "DIRECTO", "800.00"),
    }


def test_ver_cierre_del_mes_abierto_reparte_lo_compartido_con_el_vigente(
    con_el_presupuesto: TestClient, motor: Engine,
) -> None:
    # Arrange: sin regla, el genérico se queda con lo suyo (decisión 12)
    _sembrar_la_nube(motor)
    aprobado(con_el_presupuesto, "AUMENTO", (NUBE, 3, "250.00"))
    # Act
    filas = _filas_de_marzo(con_el_presupuesto)
    # Assert: el reparto de un gasto compartido usa el vigente (decisión 118)
    assert ("5204", str(TI), "CC-1920", "CENTRALIZADO", "2250.00") in filas


RESPALDO = {"cuenta": "5204", "descripcion": "Respaldo", "area_id": str(TI)}  # aún no existe
A_UNA_LINEA_NUEVA = [
    {"linea_id": str(SERVIDORES), "mes": 3, "monto": "-250.00"},
    {"linea_nueva": RESPALDO, "mes": 3, "monto": "250.00"},
]


def registrar_movimientos(
    cliente: TestClient, tipo: str, movimientos: list[dict[str, Any]]
) -> Response:
    cuerpo = {"tipo": tipo, "motivo": "Respaldo de los servidores", "movimientos": movimientos}
    return cliente.post(AJUSTES, json=cuerpo, headers=encabezado_de(ANALISTA))


def _contar_lineas(motor: Engine) -> int:
    with motor.connect() as conexion:
        return conexion.scalar(text("SELECT count(*) FROM lineas"))


def test_registrar_ajuste_con_una_linea_nueva_queda_pendiente_sin_crearla(
    con_el_presupuesto: TestClient, motor: Engine,
) -> None:
    # Act
    respuesta = registrar_movimientos(con_el_presupuesto, "TRASLADO", A_UNA_LINEA_NUEVA)
    # Assert: la línea nace al aprobar, y un rechazo no deja nada (decisiones 114 y 116)
    assert respuesta.status_code == 201, respuesta.json()
    assert respuesta.json()["movimientos"][1] == {
        "linea_id": None, "mes": 3, "monto": "250.00",
        "linea_nueva": {**RESPALDO, "generico": None},
    }
    assert _contar_lineas(motor) == 3


def test_aprobar_ajuste_con_una_linea_nueva_la_crea_con_original_en_cero_y_su_vigente(
    con_el_presupuesto: TestClient, motor: Engine,
) -> None:
    # Arrange
    registrado = registrar_movimientos(con_el_presupuesto, "TRASLADO", A_UNA_LINEA_NUEVA)
    ajuste_id = registrado.json()["id"]
    # Act
    respuesta = revisar(con_el_presupuesto, "aprobar", ajuste_id)
    # Assert: el movimiento apunta a la línea creada por el ajuste (decisión 114)
    assert respuesta.status_code == 200, respuesta.json()
    linea_id = uuid.UUID(respuesta.json()["movimientos"][1]["linea_id"])
    with motor.connect() as conexion:
        creada_por = conexion.scalar(
            text("SELECT creada_por_ajuste_id FROM lineas WHERE id = :id"), {"id": linea_id}
        )
    assert str(creada_por) == ajuste_id
    respaldo = _linea_de_la_vista(con_el_presupuesto, linea_id)
    assert (respaldo["total"], respaldo["vigente"]["total"]) == ("0.00", "250.00")


@pytest.mark.parametrize(
    ("propuesta", "codigo", "mensaje"),
    [
        ({**RESPALDO, "descripcion": "Servidores"}, 409, "Ya hay una línea 5204 «Servidores»"),
        ({**RESPALDO, "cuenta": "9999"}, 422, "La cuenta 9999 no está en el catálogo"),
        ({**RESPALDO, "generico": "CC-9999"}, 422, "El centro CC-9999 no es un genérico"),
    ],
)
def test_registrar_ajuste_con_una_linea_nueva_que_no_pasa_la_captura_da_error(
    con_el_presupuesto: TestClient, propuesta: dict[str, Any], codigo: int, mensaje: str,
) -> None:
    # Act: lleva las validaciones de la captura (decisiones 35 y 114)
    respuesta = registrar_movimientos(
        con_el_presupuesto, "AUMENTO", [{"linea_nueva": propuesta, "mes": 3, "monto": "250.00"}]
    )
    # Assert
    assert respuesta.status_code == codigo
    assert mensaje in respuesta.json()["mensaje"]


def test_aprobar_ajuste_con_una_linea_nueva_de_un_area_que_se_inactivo_da_422_y_no_la_crea(
    con_el_presupuesto: TestClient, motor: Engine,
) -> None:
    # Arrange: TI se inactivó después del registro
    registrado = registrar_movimientos(con_el_presupuesto, "TRASLADO", A_UNA_LINEA_NUEVA)
    ajuste_id = registrado.json()["id"]
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE id = :ti", **IDS)
    # Act
    respuesta = revisar(con_el_presupuesto, "aprobar", ajuste_id)
    # Assert: al aprobar se valida otra vez como en la captura (decisiones 58 y 114)
    assert respuesta.status_code == 422
    assert "El área TI está inactiva" in respuesta.json()["mensaje"]
    assert _contar_lineas(motor) == 3


def test_aprobar_el_segundo_ajuste_que_propone_la_misma_linea_nueva_da_409(
    con_el_presupuesto: TestClient,
) -> None:
    # Arrange: el primero ya la creó
    primero, segundo = (
        registrar_movimientos(con_el_presupuesto, "TRASLADO", A_UNA_LINEA_NUEVA).json()["id"]
        for _ in range(2)
    )
    revisar(con_el_presupuesto, "aprobar", primero)
    # Act
    respuesta = revisar(con_el_presupuesto, "aprobar", segundo)
    # Assert: una línea repetida es un error (decisión 35)
    assert respuesta.status_code == 409
    assert "Ya hay una línea 5204 «Respaldo»" in respuesta.json()["mensaje"]


@pytest.mark.parametrize(
    "movimiento",
    [
        {"linea_id": str(SERVIDORES), "linea_nueva": RESPALDO, "mes": 3, "monto": "250.00"},
        {"mes": 3, "monto": "250.00"},
    ],
)
def test_registrar_ajuste_con_un_movimiento_con_las_dos_lineas_o_ninguna_da_422(
    con_el_presupuesto: TestClient, movimiento: dict[str, Any],
) -> None:
    # Act
    respuesta = registrar_movimientos(con_el_presupuesto, "AUMENTO", [movimiento])
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": LINEA_O_LINEA_NUEVA}


def test_registrar_ajuste_con_la_misma_linea_nueva_con_dos_genericos_da_422(
    con_el_presupuesto: TestClient, motor: Engine,
) -> None:
    # Arrange
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id)"
        " VALUES (:c, 'CC-1920', 'Nube', 'GENERICO', :ti)",
        **IDS,
    )
    movimientos = [
        {"linea_nueva": RESPALDO, "mes": 3, "monto": "100.00"},
        {"linea_nueva": {**RESPALDO, "generico": "CC-1920"}, "mes": 4, "monto": "100.00"},
    ]
    # Act
    respuesta = registrar_movimientos(con_el_presupuesto, "AUMENTO", movimientos)
    # Assert
    assert respuesta.status_code == 422
    mensaje = "La línea nueva 5204 «Respaldo» de TI viene con dos genéricos distintos"
    assert respuesta.json() == {"mensaje": mensaje}
