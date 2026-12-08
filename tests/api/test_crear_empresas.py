"""Un administrador crea empresas desde el portal y queda como su administrador (decisión 135)."""

from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.errores import DATOS_INVALIDOS
from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    encabezado_de,
    ejecutar_sql,
    hacer_administrador,
)

NUEVA = "Empresa Nueva"
SIN_EMPRESAS_CREAR = "Te falta el permiso empresas.crear: solo un administrador crea empresas"


@pytest.fixture
def con_limpieza(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Al final borra las empresas que crearon los tests, con sus accesos."""
    yield cliente
    nuevas = "(SELECT id FROM empresas WHERE nombre = :n)"
    ejecutar_sql(motor, f"DELETE FROM accesos WHERE empresa_id IN {nuevas}", n=NUEVA)
    ejecutar_sql(motor, "DELETE FROM empresas WHERE nombre = :n", n=NUEVA)


def _crear(cliente: TestClient, nombre: str = NUEVA) -> Response:
    return cliente.post("/api/empresas", json={"nombre": nombre}, headers=encabezado_de(ANALISTA))


def _empresas(cliente: TestClient) -> list[dict[str, Any]]:
    return cliente.get("/api/empresas", headers=encabezado_de(ANALISTA)).json()


def test_crear_empresa_sin_empresas_crear_devuelve_403_y_no_la_crea(
    con_limpieza: TestClient,
) -> None:
    # Act: el analista de C no es administrador
    respuesta = _crear(con_limpieza)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": SIN_EMPRESAS_CREAR})
    assert [empresa["nombre"] for empresa in _empresas(con_limpieza)] == ["Empresa C"]


def test_crear_empresa_con_el_acceso_de_administrador_inactivo_devuelve_403(
    con_limpieza: TestClient, motor: Engine
) -> None:
    # Arrange
    hacer_administrador(motor, ANALISTA, EMPRESA_C)
    ejecutar_sql(motor, "UPDATE accesos SET activo = false WHERE usuario_id = :u", u=ANALISTA)
    # Act
    respuesta = _crear(con_limpieza)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": SIN_EMPRESAS_CREAR})


def test_crear_empresa_como_administrador_lo_deja_como_su_administrador_sin_areas(
    con_limpieza: TestClient, motor: Engine
) -> None:
    # Arrange
    hacer_administrador(motor, ANALISTA, EMPRESA_C)
    # Act
    respuesta = _crear(con_limpieza, f"  {NUEVA} ")
    # Assert: entra a ella como entra a las demás, y ve todas sus áreas (decisión 52)
    creada = respuesta.json()
    assert respuesta.status_code == 201
    assert next(e for e in _empresas(con_limpieza) if e["id"] == creada["id"]) == creada
    assert (creada["nombre"], creada["rol"]["codigo"], creada["areas"]) == (
        NUEVA, "administrador", None
    )
    assert "empresas.crear" in creada["permisos"]


def test_crear_empresa_arranca_con_los_umbrales_100_y_90(
    con_limpieza: TestClient, motor: Engine
) -> None:
    # Arrange
    hacer_administrador(motor, ANALISTA, EMPRESA_C)
    # Act
    creada = _crear(con_limpieza).json()
    # Assert (decisión 104)
    with motor.connect() as conexion:
        umbrales = conexion.execute(
            text("SELECT umbral_superior, umbral_inferior FROM empresas WHERE id = :e"),
            {"e": creada["id"]},
        ).one()
    assert tuple(umbrales) == (100, 90)


def test_crear_empresa_sin_nombre_devuelve_422(con_limpieza: TestClient, motor: Engine) -> None:
    # Arrange
    hacer_administrador(motor, ANALISTA, EMPRESA_C)
    # Act
    respuesta = _crear(con_limpieza, "   ")
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": DATOS_INVALIDOS})
