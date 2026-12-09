"""El rol Administrador crea empresas, y las reglas de la decisión 135 lo protegen."""

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    CORREO_NUEVO,
    EMPRESA_C,
    EMPRESA_D,
    ROL_DE_C,
    SEGUNDO_ANALISTA,
    crear_rol_propio,
    ejecutar_sql,
    encabezado_de,
    hacer_administrador,
)

RUTA_C = f"/api/empresas/{EMPRESA_C}"
SOLO_DEL_SISTEMA = (
    "El permiso empresas.crear es solo del rol Administrador: un rol propio no lo lleva"
)
SOLO_UN_ADMINISTRADOR = "Solo un administrador da el rol Administrador"
SOLO_UN_ADMINISTRADOR_LO_CAMBIA = (
    "Solo un administrador le cambia el rol o inactiva a quien tiene el rol Administrador"
)


def _get(cliente: TestClient, ruta: str) -> Any:
    return cliente.get(f"{RUTA_C}/{ruta}", headers=encabezado_de(ANALISTA)).json()


def _administrador(cliente: TestClient) -> str:
    return next(rol["id"] for rol in _get(cliente, "roles") if rol["codigo"] == "administrador")


def test_crear_rol_propio_con_empresas_crear_devuelve_409_y_no_lo_crea(
    cliente: TestClient,
) -> None:
    # Arrange
    cuerpo = {
        "codigo": "auditor", "nombre": "Auditor", "por_areas": False,
        "permisos": ["tablero.ver", "empresas.crear"],
    }
    # Act
    respuesta = cliente.post(f"{RUTA_C}/roles", json=cuerpo, headers=encabezado_de(ANALISTA))
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": SOLO_DEL_SISTEMA})
    assert "auditor" not in [rol["codigo"] for rol in _get(cliente, "roles")]


def test_editar_rol_propio_para_sumarle_empresas_crear_devuelve_409_y_no_lo_cambia(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    cuerpo = {"permisos": ["tablero.ver", "empresas.crear"]}
    # Act
    respuesta = cliente.patch(
        f"{RUTA_C}/roles/{ROL_DE_C}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": SOLO_DEL_SISTEMA})
    auditor = next(rol for rol in _get(cliente, "roles") if rol["id"] == str(ROL_DE_C))
    assert auditor["permisos"] == ["tablero.ver"]


def test_listar_permisos_marca_solo_empresas_crear_como_solo_del_sistema(
    cliente: TestClient,
) -> None:
    # Act
    permisos = _get(cliente, "permisos")
    # Assert: el diálogo del rol propio no lo ofrece
    assert [p["codigo"] for p in permisos if p["es_solo_del_sistema"]] == ["empresas.crear"]


def _dar_de_alta_como_administrador(cliente: TestClient) -> Response:
    cuerpo = {
        "email": CORREO_NUEVO, "password": "dieciseis-letras", "rol_id": _administrador(cliente),
        "areas": [],
    }
    return cliente.post(f"{RUTA_C}/usuarios", json=cuerpo, headers=encabezado_de(ANALISTA))


def _cambiar_a_administrador(cliente: TestClient, usuario: uuid.UUID) -> Response:
    cuerpo = {"rol_id": _administrador(cliente), "areas": []}
    return cliente.patch(
        f"{RUTA_C}/usuarios/{usuario}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )


def _rol_de(cliente: TestClient, usuario: uuid.UUID) -> str:
    usuarios = _get(cliente, "usuarios")
    return next(u["rol"]["codigo"] for u in usuarios if u["id"] == str(usuario))


def test_dar_de_alta_como_administrador_sin_serlo_devuelve_403_y_no_lo_crea(
    cliente: TestClient,
) -> None:
    # Act: el analista de C no es administrador
    respuesta = _dar_de_alta_como_administrador(cliente)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": SOLO_UN_ADMINISTRADOR})
    assert CORREO_NUEVO not in [u["email"] for u in _get(cliente, "usuarios")]


def test_cambiar_a_administrador_sin_serlo_devuelve_403_y_no_lo_cambia(
    cliente: TestClient,
) -> None:
    # Act
    respuesta = _cambiar_a_administrador(cliente, SEGUNDO_ANALISTA)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": SOLO_UN_ADMINISTRADOR})
    assert _rol_de(cliente, SEGUNDO_ANALISTA) == "analista"


def test_cambiar_a_administrador_siendo_administrador_de_otra_empresa_devuelve_403(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el rol vive en cada empresa (decisión 30): en D es administrador, en C no
    hacer_administrador(motor, ANALISTA, EMPRESA_D)
    # Act
    respuesta = _cambiar_a_administrador(cliente, SEGUNDO_ANALISTA)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": SOLO_UN_ADMINISTRADOR})


@pytest.mark.parametrize(
    ("dar_el_rol", "esperado"),
    [
        (lambda cliente: _cambiar_a_administrador(cliente, SEGUNDO_ANALISTA), 200),
        (_dar_de_alta_como_administrador, 201),
    ],
    ids=["cambiar el rol", "dar de alta"],
)
def test_dar_el_rol_administrador_siendo_administrador_lo_da(
    cliente: TestClient, motor: Engine, dar_el_rol: Any, esperado: int
) -> None:
    # Arrange
    hacer_administrador(motor, ANALISTA, EMPRESA_C)
    # Act
    respuesta = dar_el_rol(cliente)
    # Assert
    assert (respuesta.status_code, respuesta.json()["rol"]["codigo"]) == (esperado, "administrador")


def _inactivar(cliente: TestClient, usuario: uuid.UUID) -> Response:
    ruta = f"{RUTA_C}/usuarios/{usuario}/inactivar"
    return cliente.post(ruta, headers=encabezado_de(ANALISTA))


def _bajar_a_analista(cliente: TestClient, usuario: uuid.UUID) -> Response:
    analista = next(rol["id"] for rol in _get(cliente, "roles") if rol["codigo"] == "analista")
    cuerpo = {"rol_id": analista, "areas": []}
    return cliente.patch(
        f"{RUTA_C}/usuarios/{usuario}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )


def _usuario(cliente: TestClient, usuario: uuid.UUID) -> tuple[str, bool]:
    fila = next(u for u in _get(cliente, "usuarios") if u["id"] == str(usuario))
    return fila["rol"]["codigo"], fila["activo"]


@pytest.mark.parametrize(
    "cambiar", [_inactivar, _bajar_a_analista], ids=["inactivar", "quitarle el rol"]
)
def test_cambiar_a_un_administrador_sin_serlo_devuelve_403_y_no_lo_cambia(
    cliente: TestClient, motor: Engine, cambiar: Any
) -> None:
    # Arrange: el segundo analista es el administrador de C; el analista de C no lo es
    hacer_administrador(motor, SEGUNDO_ANALISTA, EMPRESA_C)
    # Act
    respuesta = cambiar(cliente, SEGUNDO_ANALISTA)
    # Assert
    esperado = (403, {"mensaje": SOLO_UN_ADMINISTRADOR_LO_CAMBIA})
    assert (respuesta.status_code, respuesta.json()) == esperado
    assert _usuario(cliente, SEGUNDO_ANALISTA) == ("administrador", True)


def test_reactivar_a_un_administrador_sin_serlo_devuelve_403_y_lo_deja_inactivo(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: volver a entrar con el rol que tenía es darle el rol otra vez
    hacer_administrador(motor, SEGUNDO_ANALISTA, EMPRESA_C)
    ejecutar_sql(
        motor, "UPDATE accesos SET activo = false WHERE usuario_id = :u AND empresa_id = :e",
        u=SEGUNDO_ANALISTA, e=EMPRESA_C,
    )
    # Act
    respuesta = cliente.post(
        f"{RUTA_C}/usuarios/{SEGUNDO_ANALISTA}/reactivar", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": SOLO_UN_ADMINISTRADOR})
    assert _usuario(cliente, SEGUNDO_ANALISTA) == ("administrador", False)


@pytest.mark.parametrize(
    ("cambiar", "esperado"),
    [(_inactivar, ("administrador", False)), (_bajar_a_analista, ("analista", True))],
    ids=["inactivar", "quitarle el rol"],
)
def test_cambiar_a_un_administrador_siendo_administrador_lo_cambia(
    cliente: TestClient, motor: Engine, cambiar: Any, esperado: tuple[str, bool]
) -> None:
    # Arrange
    hacer_administrador(motor, SEGUNDO_ANALISTA, EMPRESA_C)
    hacer_administrador(motor, ANALISTA, EMPRESA_C)
    # Act
    respuesta = cambiar(cliente, SEGUNDO_ANALISTA)
    # Assert
    assert respuesta.status_code == 200
    assert _usuario(cliente, SEGUNDO_ANALISTA) == esperado
