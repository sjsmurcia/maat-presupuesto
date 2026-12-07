"""Los usuarios de una empresa los administra quien tiene usuarios.editar (decisiones 30 y 52)."""

from typing import Any

from fastapi.testclient import TestClient
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ADMINISTRACION,
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    SEGUNDO_ANALISTA,
    encabezado_de,
    ejecutar_sql,
    sembrar_un_responsable_en_c,
)

RUTA_C = f"/api/empresas/{EMPRESA_C}/usuarios"


def _roles(motor: Engine) -> dict[str, dict[str, str]]:
    """El id, el código y el nombre de los dos roles de la v1, como los devuelve la API."""
    with motor.connect() as conexion:
        filas = conexion.exec_driver_sql("SELECT id, codigo, nombre FROM roles").all()
    return {
        codigo: {"id": str(id_), "codigo": codigo, "nombre": nombre}
        for id_, codigo, nombre in filas
    }


def _listar(cliente: TestClient) -> list[dict[str, Any]]:
    return cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()


def test_listar_usuarios_trae_los_de_la_empresa_con_su_rol_y_sus_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable entra a C con Administración; a D entra solo él
    sembrar_un_responsable_en_c(motor)
    roles = _roles(motor)
    # Act
    usuarios = _listar(cliente)
    # Assert
    assert usuarios == [
        {"id": str(ANALISTA), "email": "analista@ejemplo.edu", "rol": roles["analista"],
         "areas": None, "activo": True},
        {"id": str(RESPONSABLE), "email": "responsable@ejemplo.edu", "rol": roles["responsable"],
         "areas": [str(ADMINISTRACION)], "activo": True},
        {"id": str(SEGUNDO_ANALISTA), "email": "segundo@ejemplo.edu", "rol": roles["analista"],
         "areas": None, "activo": True},
    ]


def test_listar_usuarios_con_un_acceso_inactivo_lo_trae_inactivo(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(
        motor, "UPDATE accesos SET activo = false WHERE usuario_id = :s", s=SEGUNDO_ANALISTA
    )
    # Act
    usuarios = _listar(cliente)
    # Assert
    assert [(u["email"], u["activo"]) for u in usuarios] == [
        ("analista@ejemplo.edu", True), ("segundo@ejemplo.edu", False)
    ]


def test_listar_usuarios_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_D}/usuarios", headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso usuarios.editar en esta empresa"}


def test_listar_usuarios_de_una_empresa_sin_acceso_devuelve_404(cliente: TestClient) -> None:
    # Act: el analista de C no entra a D
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_D}/usuarios", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.status_code == 404
