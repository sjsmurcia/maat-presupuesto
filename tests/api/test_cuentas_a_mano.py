"""Las cuentas a mano: agregar, renombrar e inactivar, sin borrar (decisiones 39, 70, 122 y 123)."""

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response

from tests.api.datos_de_prueba import ANALISTA, EMPRESA_C, EMPRESA_D, RESPONSABLE, encabezado_de

RUTA_C = f"/api/empresas/{EMPRESA_C}/cuentas"


def _enviar(
    cliente: TestClient, metodo: str, ruta: str, cuerpo: dict[str, Any],
    usuario: uuid.UUID = ANALISTA,
) -> Response:
    return cliente.request(metodo, ruta, json=cuerpo, headers=encabezado_de(usuario))


def test_agregar_cuenta_la_guarda_activa_bajo_su_grupo(cliente: TestClient) -> None:
    # Act
    cuerpo = {"codigo": "5205", "nombre": "Antivirus", "codigo_superior": "5",
              "naturaleza": "GASTO", "es_detalle": True}
    respuesta = _enviar(cliente, "POST", RUTA_C, cuerpo)
    # Assert
    assert respuesta.status_code == 201
    esperado = {**cuerpo, "activa": True, "recibe_presupuesto": True, "se_reparte": True}
    assert respuesta.json() == esperado


@pytest.mark.parametrize(
    ("cambios", "subcadena"),
    [
        ({"codigo": "5204"}, "5204 ya existe"),
        ({"codigo_superior": "5204"}, "superior 5204 es de detalle"),
        ({"naturaleza": "INGRESO"}, "superior 5 es de GASTO, no de INGRESO"),
        ({"naturaleza": "GASTOS"}, "naturaleza «GASTOS» no existe"),
    ],
)
def test_agregar_cuenta_que_no_puede_entrar_devuelve_422_y_no_la_guarda(
    cliente: TestClient, cambios: dict[str, str], subcadena: str
) -> None:
    # Act: las mismas reglas que una fila de la plantilla (decisión 122)
    cuerpo = {"codigo": "5205", "nombre": "Antivirus", "codigo_superior": "5",
              "naturaleza": "GASTO", "es_detalle": True, **cambios}
    respuesta = _enviar(cliente, "POST", RUTA_C, cuerpo)
    # Assert
    assert respuesta.status_code == 422
    assert subcadena in respuesta.json()["mensaje"]
    cuentas = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    assert [cuenta["codigo"] for cuenta in cuentas] == ["5", "5204", "5299"]


def test_agregar_cuenta_bajo_una_inactiva_devuelve_422(cliente: TestClient) -> None:
    # Arrange: el árbol se inactiva de abajo hacia arriba (decisión 123)
    for codigo in ("5204", "5"):
        assert _enviar(cliente, "POST", f"{RUTA_C}/{codigo}/inactivar", {}).status_code == 200
    # Act
    cuerpo = {"codigo": "5205", "nombre": "Antivirus", "codigo_superior": "5",
              "naturaleza": "GASTO", "es_detalle": True}
    respuesta = _enviar(cliente, "POST", RUTA_C, cuerpo)
    # Assert: lo inactivo no recibe nada nuevo (decisión 120)
    mensaje = "La cuenta superior 5 está inactiva"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_renombrar_cuenta_cambia_el_nombre_y_nada_mas(cliente: TestClient) -> None:
    # Act
    respuesta = _enviar(cliente, "PATCH", f"{RUTA_C}/5204", {"nombre": "Nube y correo"})
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == {
        "codigo": "5204", "nombre": "Nube y correo", "codigo_superior": "5",
        "naturaleza": "GASTO", "es_detalle": True, "activa": True, "recibe_presupuesto": True,
        "se_reparte": True,
    }


@pytest.mark.parametrize(
    ("metodo", "ruta", "cuerpo"),
    [("PATCH", "/9999", {"nombre": "Otra"}), ("POST", "/9999/inactivar", {})],
    ids=["renombrar", "inactivar"],
)
def test_cambiar_cuenta_que_no_existe_devuelve_404(
    cliente: TestClient, metodo: str, ruta: str, cuerpo: dict[str, Any]
) -> None:
    # Act
    respuesta = _enviar(cliente, metodo, f"{RUTA_C}{ruta}", cuerpo)
    # Assert
    mensaje = "No existe la cuenta 9999"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_inactivar_cuenta_sin_cuentas_activas_debajo_la_deja_inactiva(
    cliente: TestClient,
) -> None:
    # Act: sus líneas se quedan, como las de un área inactiva (decisiones 58 y 123)
    respuesta = _enviar(cliente, "POST", f"{RUTA_C}/5204/inactivar", {})
    # Assert
    assert respuesta.status_code == 200
    assert (respuesta.json()["codigo"], respuesta.json()["activa"]) == ("5204", False)


def test_inactivar_cuenta_con_cuentas_activas_debajo_devuelve_409_y_las_nombra(
    cliente: TestClient,
) -> None:
    # Act
    respuesta = _enviar(cliente, "POST", f"{RUTA_C}/5/inactivar", {})
    # Assert: la 5299 ya está inactiva y no la detiene
    mensaje = "La cuenta 5 todavía tiene debajo las cuentas activas 5204"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})
    cuentas = cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()
    assert [cuenta["activa"] for cuenta in cuentas] == [True, True, False]


@pytest.mark.parametrize(
    ("metodo", "ruta", "cuerpo"),
    [
        ("POST", "", {"codigo": "4102", "nombre": "Ventas", "naturaleza": "INGRESO",
                      "es_detalle": True}),
        ("PATCH", "/4101", {"nombre": "Ventas al contado"}),
        ("POST", "/4101/inactivar", {}),
    ],
)
def test_editar_las_cuentas_sin_catalogo_editar_devuelve_403(
    cliente: TestClient, metodo: str, ruta: str, cuerpo: dict[str, Any]
) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _enviar(
        cliente, metodo, f"/api/empresas/{EMPRESA_D}/cuentas{ruta}", cuerpo, usuario=RESPONSABLE
    )
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
