"""Los roles que se le pueden dar a un usuario, con sus permisos (decisiones 30 y 52)."""

from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    ROL_DE_C,
    ROL_DE_D,
    SEGUNDO_ANALISTA,
    crear_rol_propio,
    encabezado_de,
    ejecutar_sql,
)

RUTA_C = f"/api/empresas/{EMPRESA_C}/roles"
DEL_ANALISTA = [
    "catalogo.editar", "cierre.ejecutar", "presupuesto.ajustar", "presupuesto.aprobar",
    "presupuesto.editar", "presupuesto.ver", "real.cargar", "reglas.editar", "reportes.ver",
    "tablero.ver", "usuarios.editar",
]
DEL_RESPONSABLE = ["presupuesto.ver", "reportes.ver", "tablero.ver"]
DEL_ADMINISTRADOR = sorted([*DEL_ANALISTA, "empresas.crear"])  # decisión 135


@pytest.fixture
def con_un_rol_inactivo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un rol que ya no se da; al final se borra, porque los roles no son de una empresa."""
    ejecutar_sql(
        motor,
        "INSERT INTO roles (codigo, nombre, activo) VALUES ('auditor', 'Auditor', false)",
    )
    yield cliente
    ejecutar_sql(motor, "DELETE FROM roles WHERE codigo = 'auditor'")


def test_listar_roles_trae_los_tres_del_sistema_con_sus_permisos(cliente: TestClient) -> None:
    # Act
    roles = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    # Assert: el responsable es el único por áreas (decisión 131)
    assert [
        (r["codigo"], r["nombre"], r["es_sistema"], r["por_areas"], r["permisos"]) for r in roles
    ] == [
        ("administrador", "Administrador", True, False, DEL_ADMINISTRADOR),
        ("analista", "Analista de presupuesto", True, False, DEL_ANALISTA),
        ("responsable", "Responsable de área", True, True, DEL_RESPONSABLE),
    ]


def test_listar_roles_no_trae_uno_inactivo(con_un_rol_inactivo: TestClient) -> None:
    # Act
    roles = con_un_rol_inactivo.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    # Assert
    assert [rol["codigo"] for rol in roles] == ["administrador", "analista", "responsable"]


def test_listar_roles_trae_los_del_sistema_y_los_propios_de_la_empresa(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: un rol propio de C y otro de D (Jira MP-1, comentario 10379)
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    crear_rol_propio(motor, ROL_DE_D, EMPRESA_D, "Auditor de D", "tablero.ver")
    # Act
    roles = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    # Assert: el de D no se ve desde C
    assert [(r["nombre"], r["es_sistema"], r["permisos"]) for r in roles] == [
        ("Administrador", True, DEL_ADMINISTRADOR),
        ("Analista de presupuesto", True, DEL_ANALISTA),
        ("Auditor de C", False, ["tablero.ver"]),
        ("Responsable de área", True, DEL_RESPONSABLE),
    ]


def test_listar_roles_con_un_rol_propio_que_administra_deja_pasar(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el segundo analista entra a C con un rol propio que administra los usuarios
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Administrador de C", "usuarios.editar")
    ejecutar_sql(
        motor, "UPDATE accesos SET rol_id = :r WHERE usuario_id = :s", r=ROL_DE_C, s=SEGUNDO_ANALISTA
    )
    # Act
    respuesta = cliente.get(RUTA_C, headers=encabezado_de(SEGUNDO_ANALISTA))
    # Assert
    assert respuesta.status_code == 200


def test_listar_roles_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_D}/roles", headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso usuarios.editar en esta empresa"}


def test_listar_permisos_trae_los_doce_por_codigo_con_su_nombre(cliente: TestClient) -> None:
    # Act
    permisos = cliente.get(
        f"/api/empresas/{EMPRESA_C}/permisos", headers=encabezado_de(ANALISTA)
    ).json()
    # Assert: los mismos que lleva el administrador (decisiones 131 y 135)
    assert [permiso["codigo"] for permiso in permisos] == DEL_ADMINISTRADOR
    assert permisos[-1] == {
        "codigo": "usuarios.editar", "nombre": "Administrar los usuarios y sus roles",
        "es_solo_del_sistema": False,
    }


def test_listar_permisos_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_D}/permisos", headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403


ROL_NUEVO = {
    "codigo": "auditor",
    "nombre": "Auditor",
    "por_areas": True,
    # ni en el orden de los códigos ni en el de la base
    "permisos": ["tablero.ver", "presupuesto.ver", "cierre.ejecutar"],
}


def _crear_rol(cliente: TestClient, **cambios: Any) -> Response:
    return cliente.post(RUTA_C, json={**ROL_NUEVO, **cambios}, headers=encabezado_de(ANALISTA))


def test_crear_rol_lo_devuelve_propio_con_sus_permisos_por_codigo(cliente: TestClient) -> None:
    # Act
    respuesta = _crear_rol(cliente)
    # Assert
    assert respuesta.status_code == 201
    assert {clave: valor for clave, valor in respuesta.json().items() if clave != "id"} == {
        "codigo": "auditor",
        "nombre": "Auditor",
        "es_sistema": False,
        "por_areas": True,
        "permisos": ["cierre.ejecutar", "presupuesto.ver", "tablero.ver"],
    }


def test_crear_rol_queda_en_la_lista_de_la_empresa_con_sus_permisos(cliente: TestClient) -> None:
    # Arrange
    rol_id = _crear_rol(cliente).json()["id"]
    # Act
    roles = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    # Assert
    assert [(r["id"], r["permisos"]) for r in roles if not r["es_sistema"]] == [
        (rol_id, ["cierre.ejecutar", "presupuesto.ver", "tablero.ver"])
    ]


def test_crear_rol_es_de_la_empresa_de_la_ruta(cliente: TestClient, motor: Engine) -> None:
    # Act
    rol_id = _crear_rol(cliente).json()["id"]
    # Assert: un rol que crea una empresa es solo de ella (Jira MP-1, comentario 10379)
    with motor.connect() as conexion:
        empresa = conexion.scalar(text("SELECT empresa_id FROM roles WHERE id = :r"), {"r": rol_id})
    assert empresa == EMPRESA_C


def test_crear_rol_con_un_permiso_repetido_lo_guarda_una_vez(cliente: TestClient) -> None:
    # Act
    rol = _crear_rol(cliente, permisos=["tablero.ver", "tablero.ver"]).json()
    # Assert
    assert rol["permisos"] == ["tablero.ver"]


def test_crear_rol_con_el_codigo_de_otro_de_la_empresa_devuelve_409(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: su código es «auditor»
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor", "tablero.ver")
    # Act
    respuesta = _crear_rol(cliente, codigo=" auditor ")
    # Assert: el código es único en la empresa (Jira MP-1, comentario 10381)
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": "Ya hay un rol con el código auditor en esta empresa"}


def test_crear_rol_con_el_codigo_de_uno_de_otra_empresa_lo_crea(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_D, EMPRESA_D, "Auditor", "tablero.ver")
    # Act
    respuesta = _crear_rol(cliente)
    # Assert
    assert respuesta.status_code == 201


@pytest.mark.parametrize("codigo", ["analista", "responsable", "administrador"])
def test_crear_rol_con_el_codigo_de_uno_del_sistema_devuelve_409(
    cliente: TestClient, codigo: str
) -> None:
    # Act
    respuesta = _crear_rol(cliente, codigo=codigo)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {
        "mensaje": f"El código {codigo} es de un rol del sistema: elige otro"
    }


def test_crear_rol_con_un_permiso_que_no_existe_devuelve_422(cliente: TestClient) -> None:
    # Act
    respuesta = _crear_rol(cliente, permisos=["tablero.ver", "presupuesto.borrar"])
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": "No existe el permiso presupuesto.borrar"}


@pytest.mark.parametrize("campo", ["codigo", "nombre"])
def test_crear_rol_con_el_codigo_o_el_nombre_en_blanco_devuelve_422(
    cliente: TestClient, campo: str
) -> None:
    # Act
    respuesta = _crear_rol(cliente, **{campo: "   "})
    # Assert
    assert respuesta.status_code == 422


def test_crear_rol_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/roles", json=ROL_NUEVO, headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403


SIN_QUIEN_ADMINISTRE = (
    "Sin este permiso, nadie administraría los usuarios de esta empresa: dale usuarios.editar"
    " a otro rol con usuarios activos antes"
)


def _editar_rol(cliente: TestClient, rol_id: object, **cambios: Any) -> Response:
    return cliente.patch(f"{RUTA_C}/{rol_id}", json=cambios, headers=encabezado_de(ANALISTA))


def _dar_el_rol_de_c(motor: Engine, *usuarios: object, activo: bool = True) -> None:
    """Los accesos a C de esos usuarios pasan al rol propio de C."""
    ejecutar_sql(
        motor,
        "UPDATE accesos SET rol_id = :r, activo = :a"
        " WHERE empresa_id = :c AND usuario_id = ANY(:u)",
        r=ROL_DE_C, a=activo, c=EMPRESA_C, u=list(usuarios),
    )


def test_editar_rol_cambia_su_nombre_si_es_por_areas_y_sus_permisos(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    cambios = {"nombre": " Auditor ", "por_areas": True, "permisos": ROL_NUEVO["permisos"]}
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, **cambios)
    # Assert: el código no cambia, como en las cuentas
    assert respuesta.json() == {
        "id": str(ROL_DE_C),
        "codigo": "auditor_de_c",
        "nombre": "Auditor",
        "es_sistema": False,
        "por_areas": True,
        "permisos": ["cierre.ejecutar", "presupuesto.ver", "tablero.ver"],
    }


def test_editar_rol_con_solo_el_nombre_deja_lo_demas_como_estaba(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    # Act
    rol = _editar_rol(cliente, ROL_DE_C, nombre="Auditor").json()
    # Assert
    assert (rol["nombre"], rol["por_areas"], rol["permisos"]) == ("Auditor", False, ["tablero.ver"])


def test_editar_rol_guarda_los_permisos_que_entran_y_borra_los_que_salen(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver", "presupuesto.ver")
    # Act
    _editar_rol(cliente, ROL_DE_C, permisos=["cierre.ejecutar", "tablero.ver"])
    # Assert: los del sistema no pierden los que salen de este
    roles = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    assert [(r["codigo"], r["permisos"]) for r in roles] == [
        ("administrador", DEL_ADMINISTRADOR),
        ("analista", DEL_ANALISTA),
        ("auditor_de_c", ["cierre.ejecutar", "tablero.ver"]),
        ("responsable", DEL_RESPONSABLE),
    ]


def test_editar_rol_del_sistema_devuelve_409(cliente: TestClient) -> None:
    # Arrange
    roles = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    analista = next(rol["id"] for rol in roles if rol["codigo"] == "analista")
    # Act
    respuesta = _editar_rol(cliente, analista, nombre="Otro nombre")
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": "Los roles del sistema no se editan"}


def test_editar_rol_de_otra_empresa_devuelve_404(cliente: TestClient, motor: Engine) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_D, EMPRESA_D, "Auditor de D", "tablero.ver")
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_D, nombre="Auditor")
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el rol {ROL_DE_D} en esta empresa"}


@pytest.mark.parametrize(
    ("usuarios", "activo", "mensaje"),
    [
        (
            [SEGUNDO_ANALISTA], False,
            "El rol Auditor de C lo tiene 1 usuario: cámbiale el rol antes de cambiar si es por"
            " áreas",
        ),
        (
            [ANALISTA, SEGUNDO_ANALISTA], True,
            "El rol Auditor de C lo tienen 2 usuarios: cámbiales el rol antes de cambiar si es"
            " por áreas",
        ),
    ],
    ids=["uno inactivo", "dos activos"],
)
def test_editar_rol_cambiar_si_es_por_areas_con_usuarios_devuelve_409(
    cliente: TestClient, motor: Engine, usuarios: list[object], activo: bool, mensaje: str
) -> None:
    # Arrange: el rol también administra, para que el analista lo pueda editar
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "usuarios.editar")
    _dar_el_rol_de_c(motor, *usuarios, activo=activo)
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, por_areas=True)
    # Assert: complemento de la decisión 131 (Jira MP-1, comentario 10382)
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": mensaje}


def test_editar_rol_con_usuarios_y_el_mismo_por_areas_lo_edita(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    _dar_el_rol_de_c(motor, SEGUNDO_ANALISTA)
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, nombre="Auditor", por_areas=False)
    # Assert
    assert respuesta.status_code == 200


@pytest.mark.parametrize(
    ("usuarios", "segundo_activo"),
    [([ANALISTA], False), ([ANALISTA, SEGUNDO_ANALISTA], True)],
    ids=["el otro está inactivo", "el otro tiene el mismo rol"],
)
def test_editar_rol_quitar_usuarios_editar_sin_otro_que_administre_devuelve_409(
    cliente: TestClient, motor: Engine, usuarios: list[object], segundo_activo: bool
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Administrador de C", "usuarios.editar")
    _dar_el_rol_de_c(motor, *usuarios)
    ejecutar_sql(
        motor, "UPDATE accesos SET activo = :a WHERE usuario_id = :s", a=segundo_activo,
        s=SEGUNDO_ANALISTA,
    )
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, permisos=["tablero.ver"])
    # Assert: complemento de la decisión 131 (Jira MP-1, comentarios 10377 y 10383)
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": SIN_QUIEN_ADMINISTRE}


def test_editar_rol_quitar_usuarios_editar_con_otro_que_administra_lo_quita(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el segundo analista sigue administrando C
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Administrador de C", "usuarios.editar")
    _dar_el_rol_de_c(motor, ANALISTA)
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, permisos=["tablero.ver"])
    # Assert
    assert respuesta.json()["permisos"] == ["tablero.ver"]


def test_editar_rol_con_un_permiso_que_no_existe_devuelve_422(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, permisos=["presupuesto.borrar"])
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": "No existe el permiso presupuesto.borrar"}


def test_editar_rol_con_el_nombre_en_blanco_devuelve_422(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    # Act
    respuesta = _editar_rol(cliente, ROL_DE_C, nombre="   ")
    # Assert
    assert respuesta.status_code == 422


def test_editar_rol_sin_usuarios_editar_devuelve_403(cliente: TestClient, motor: Engine) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_D, EMPRESA_D, "Auditor de D", "tablero.ver")
    # Act
    respuesta = cliente.patch(
        f"/api/empresas/{EMPRESA_D}/roles/{ROL_DE_D}", json={"nombre": "Auditor"},
        headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    assert respuesta.status_code == 403
