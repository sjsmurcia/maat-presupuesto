"""Los usuarios de una empresa los administra quien tiene usuarios.editar (decisiones 30 y 52)."""

from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ADMINISTRACION,
    ANALISTA,
    AREA_D,
    EMPRESA_C,
    EMPRESA_D,
    NOMINA,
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


def _cambiar(
    cliente: TestClient, motor: Engine, usuario: object, rol: str, areas: list[object]
) -> Response:
    """El analista le cambia a un usuario de C el rol (por su código) y las áreas."""
    cuerpo = {"rol_id": _roles(motor)[rol]["id"], "areas": [str(area) for area in areas]}
    return cliente.patch(f"{RUTA_C}/{usuario}", json=cuerpo, headers=encabezado_de(ANALISTA))


def _usuario(cliente: TestClient, usuario: object) -> dict[str, Any]:
    return next(u for u in _listar(cliente) if u["id"] == str(usuario))


def test_cambiar_rol_de_analista_a_responsable_le_pone_sus_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = _cambiar(cliente, motor, SEGUNDO_ANALISTA, "responsable", [NOMINA])
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == _usuario(cliente, SEGUNDO_ANALISTA)
    assert (respuesta.json()["rol"]["codigo"], respuesta.json()["areas"]) == (
        "responsable", [str(NOMINA)]
    )


def test_cambiar_areas_quita_las_que_salen_y_agrega_las_que_entran(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable ve Administración
    sembrar_un_responsable_en_c(motor)
    # Act
    _cambiar(cliente, motor, RESPONSABLE, "responsable", [NOMINA])
    # Assert
    assert _usuario(cliente, RESPONSABLE)["areas"] == [str(NOMINA)]


def test_cambiar_rol_de_responsable_a_analista_le_quita_las_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    # Act
    _cambiar(cliente, motor, RESPONSABLE, "analista", [])
    # Assert: sin áreas ve todas (decisión 52)
    usuario = _usuario(cliente, RESPONSABLE)
    assert (usuario["rol"]["codigo"], usuario["areas"]) == ("analista", None)


@pytest.mark.parametrize(
    ("rol", "areas", "mensaje"),
    [
        ("responsable", [], "El rol Responsable de área es por áreas: elige al menos un área"),
        ("analista", [NOMINA],
         "El rol Analista de presupuesto ve todas las áreas: no lleva áreas"),
        ("responsable", [AREA_D], f"El área {AREA_D} no es de esta empresa"),
    ],
)
def test_cambiar_rol_y_areas_que_no_van_devuelve_422_y_no_cambia_nada(
    cliente: TestClient, motor: Engine, rol: str, areas: list[object], mensaje: str
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    antes = _usuario(cliente, RESPONSABLE)
    # Act
    respuesta = _cambiar(cliente, motor, RESPONSABLE, rol, areas)
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": mensaje}
    assert _usuario(cliente, RESPONSABLE) == antes


def test_cambiar_a_un_rol_que_no_existe_devuelve_422(cliente: TestClient) -> None:
    # Act: el id de una empresa no es el de un rol
    cuerpo = {"rol_id": str(EMPRESA_C), "areas": []}
    respuesta = cliente.patch(
        f"{RUTA_C}/{SEGUNDO_ANALISTA}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": f"No existe el rol {EMPRESA_C}"}


def test_cambiar_a_un_usuario_sin_acceso_a_la_empresa_devuelve_404(
    cliente: TestClient, motor: Engine
) -> None:
    # Act: el responsable entra a D, no a C
    respuesta = _cambiar(cliente, motor, RESPONSABLE, "analista", [])
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el usuario {RESPONSABLE} en esta empresa"}


def test_cambiar_sin_usuarios_editar_devuelve_403(cliente: TestClient, motor: Engine) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    cuerpo = {"rol_id": _roles(motor)["analista"]["id"], "areas": []}
    respuesta = cliente.patch(
        f"/api/empresas/{EMPRESA_D}/usuarios/{RESPONSABLE}",
        json=cuerpo, headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    assert respuesta.status_code == 403
