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
    "presupuesto.editar", "presupuesto.ver", "real.cargar", "reglas.editar", "tablero.ver",
    "usuarios.editar",
]


@pytest.fixture
def con_un_rol_inactivo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un rol que ya no se da; al final se borra, porque los roles no son de una empresa."""
    ejecutar_sql(
        motor,
        "INSERT INTO roles (codigo, nombre, activo) VALUES ('auditor', 'Auditor', false)",
    )
    yield cliente
    ejecutar_sql(motor, "DELETE FROM roles WHERE codigo = 'auditor'")


def test_listar_roles_trae_los_dos_de_la_v1_con_sus_permisos(cliente: TestClient) -> None:
    # Act
    roles = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    # Assert: el responsable es el único por áreas (decisión 131)
    assert [
        (r["codigo"], r["nombre"], r["es_sistema"], r["por_areas"], r["permisos"]) for r in roles
    ] == [
        ("analista", "Analista de presupuesto", True, False, DEL_ANALISTA),
        ("responsable", "Responsable de área", True, True, ["presupuesto.ver", "tablero.ver"]),
    ]


def test_listar_roles_no_trae_uno_inactivo(con_un_rol_inactivo: TestClient) -> None:
    # Act
    roles = con_un_rol_inactivo.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    # Assert
    assert [rol["codigo"] for rol in roles] == ["analista", "responsable"]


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
        ("Analista de presupuesto", True, DEL_ANALISTA),
        ("Auditor de C", False, ["tablero.ver"]),
        ("Responsable de área", True, ["presupuesto.ver", "tablero.ver"]),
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


def test_listar_permisos_trae_los_diez_por_codigo_con_su_nombre(cliente: TestClient) -> None:
    # Act
    permisos = cliente.get(
        f"/api/empresas/{EMPRESA_C}/permisos", headers=encabezado_de(ANALISTA)
    ).json()
    # Assert: los mismos que lleva el analista (decisión 131)
    assert [permiso["codigo"] for permiso in permisos] == DEL_ANALISTA
    assert permisos[-1] == {
        "codigo": "usuarios.editar", "nombre": "Administrar los usuarios y sus roles"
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


@pytest.mark.parametrize("codigo", ["analista", "responsable"])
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
