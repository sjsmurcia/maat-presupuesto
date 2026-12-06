"""Las áreas a mano: agregar y renombrar, sin borrar (decisiones 39, 49 y 120)."""

import uuid
from collections.abc import Iterator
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
    encabezado_de,
    ejecutar_sql,
)

RUTA_C = f"/api/empresas/{EMPRESA_C}"


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """La empresa C con Administración y su sub-área Nómina."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES"
        " (:adm, :c, 'ADM', 'Administración', NULL), (:nom, :c, 'NOM', 'Nómina', :adm)",
        adm=ADMINISTRACION, nom=NOMINA, c=EMPRESA_C,
    )
    yield cliente


def _enviar(
    cliente: TestClient, metodo: str, ruta: str, cuerpo: dict[str, Any],
    usuario: uuid.UUID = ANALISTA,
) -> Response:
    return cliente.request(metodo, ruta, json=cuerpo, headers=encabezado_de(usuario))


def test_agregar_area_la_guarda_activa_bajo_su_superior(con_catalogo: TestClient) -> None:
    # Act
    cuerpo = {"codigo": "SOP", "nombre": "Soporte", "area_superior_id": str(NOMINA)}
    respuesta = _enviar(con_catalogo, "POST", f"{RUTA_C}/areas", cuerpo)
    # Assert
    assert respuesta.status_code == 201
    area = respuesta.json()
    assert (area["codigo"], area["area_superior_id"], area["activa"]) == ("SOP", str(NOMINA), True)


@pytest.mark.parametrize(
    ("cuerpo", "subcadena"),
    [
        ({"codigo": "ADM", "nombre": "Gerencia"}, "ADM ya existe"),
        ({"codigo": "GER", "nombre": "Nómina"}, "«Nómina» ya es de otra área"),
        ({"codigo": "SOP", "nombre": "Soporte", "area_superior_id": str(AREA_D)},
         f"El área superior {AREA_D} no es de esta empresa"),
    ],
)
def test_agregar_area_que_no_puede_entrar_devuelve_422_y_no_la_guarda(
    con_catalogo: TestClient, cuerpo: dict[str, Any], subcadena: str
) -> None:
    # Act: las mismas reglas que una fila de la plantilla; el área de D no es de C
    respuesta = _enviar(con_catalogo, "POST", f"{RUTA_C}/areas", cuerpo)
    # Assert
    assert respuesta.status_code == 422
    assert subcadena in respuesta.json()["mensaje"]
    areas = con_catalogo.get(f"{RUTA_C}/areas", headers=encabezado_de(ANALISTA)).json()
    assert [area["codigo"] for area in areas] == ["ADM", "NOM"]


def test_agregar_area_bajo_una_superior_inactiva_devuelve_422(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE id = :nom", nom=NOMINA)
    # Act
    cuerpo = {"codigo": "SOP", "nombre": "Soporte", "area_superior_id": str(NOMINA)}
    respuesta = _enviar(con_catalogo, "POST", f"{RUTA_C}/areas", cuerpo)
    # Assert: lo inactivo no recibe nada nuevo (decisión 120)
    mensaje = "El área superior NOM está inactiva"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_renombrar_area_cambia_el_nombre_y_no_el_codigo(con_catalogo: TestClient) -> None:
    # Act
    ruta = f"{RUTA_C}/areas/{NOMINA}"
    respuesta = _enviar(con_catalogo, "PATCH", ruta, {"nombre": "Planillas"})
    # Assert
    assert respuesta.status_code == 200
    area = respuesta.json()
    assert (area["codigo"], area["nombre"], area["area_superior_id"]) == (
        "NOM", "Planillas", str(ADMINISTRACION)
    )


def test_renombrar_area_con_el_nombre_de_otra_devuelve_422(con_catalogo: TestClient) -> None:
    # Act
    ruta = f"{RUTA_C}/areas/{NOMINA}"
    respuesta = _enviar(con_catalogo, "PATCH", ruta, {"nombre": "Administración"})
    # Assert
    mensaje = "El nombre «Administración» ya es de otra área"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_renombrar_area_de_otra_empresa_devuelve_404(con_catalogo: TestClient) -> None:
    # Act: el área de D no se ve desde C
    respuesta = _enviar(con_catalogo, "PATCH", f"{RUTA_C}/areas/{AREA_D}", {"nombre": "Otra"})
    # Assert
    mensaje = f"No existe el área {AREA_D}"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


@pytest.mark.parametrize(
    ("metodo", "ruta", "cuerpo"),
    [
        ("POST", "areas", {"codigo": "SOP", "nombre": "Soporte"}),
        ("PATCH", f"areas/{AREA_D}", {"nombre": "Tecnología"}),
    ],
)
def test_editar_el_catalogo_sin_catalogo_editar_devuelve_403(
    cliente: TestClient, metodo: str, ruta: str, cuerpo: dict[str, str]
) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _enviar(
        cliente, metodo, f"/api/empresas/{EMPRESA_D}/{ruta}", cuerpo, usuario=RESPONSABLE
    )
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
