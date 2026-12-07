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
