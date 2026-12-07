"""Los roles que se le pueden dar a un usuario, con sus permisos (decisiones 30 y 52)."""

from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import Engine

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
