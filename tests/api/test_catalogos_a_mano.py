"""Las áreas y los centros a mano: agregar y renombrar, sin borrar (decisiones 39, 49 y 120)."""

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
    """La empresa C con Administración, su sub-área Nómina y el centro CC-1600."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES"
        " (:adm, :c, 'ADM', 'Administración', NULL), (:nom, :c, 'NOM', 'Nómina', :adm)",
        adm=ADMINISTRACION, nom=NOMINA, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id)"
        " VALUES (:c, 'CC-1600', 'Administración', 'ESPECIFICO', :adm)",
        c=EMPRESA_C, adm=ADMINISTRACION,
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


def test_agregar_centro_lo_guarda_activo_con_su_tipo_su_area_y_su_superior(
    con_catalogo: TestClient,
) -> None:
    # Act
    cuerpo = {
        "codigo": "CC-1610", "nombre": "Nómina", "codigo_superior": "CC-1600",
        "tipo": "ESPECIFICO", "area_id": str(NOMINA),
    }
    respuesta = _enviar(con_catalogo, "POST", f"{RUTA_C}/centros", cuerpo)
    # Assert
    assert respuesta.status_code == 201
    assert respuesta.json() == {**cuerpo, "activo": True, "recibe_de_reglas": True}


@pytest.mark.parametrize(
    ("cambios", "subcadena"),
    [
        ({"codigo": "CC-1600"}, "CC-1600 ya existe"),
        ({"tipo": "COSTO"}, "tipo «COSTO» no existe"),
        ({"codigo_superior": "CC-9999"}, "superior CC-9999 no existe"),
        ({"area_id": str(AREA_D)}, f"El área {AREA_D} no es de esta empresa"),
    ],
)
def test_agregar_centro_que_no_puede_entrar_devuelve_422(
    con_catalogo: TestClient, cambios: dict[str, str], subcadena: str
) -> None:
    # Act
    cuerpo = {"codigo": "CC-1610", "nombre": "Nómina", "tipo": "ESPECIFICO",
              "area_id": str(NOMINA), **cambios}
    respuesta = _enviar(con_catalogo, "POST", f"{RUTA_C}/centros", cuerpo)
    # Assert
    assert respuesta.status_code == 422
    assert subcadena in respuesta.json()["mensaje"]


@pytest.mark.parametrize(
    ("cambios", "mensaje"),
    [
        ({"area_id": str(NOMINA)}, "El área NOM está inactiva"),
        ({"codigo_superior": "CC-1600"}, "El centro superior CC-1600 está inactivo"),
    ],
)
def test_agregar_centro_en_lo_inactivo_devuelve_422(
    con_catalogo: TestClient, motor: Engine, cambios: dict[str, str], mensaje: str
) -> None:
    # Arrange: Nómina y CC-1600 quedan inactivos
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE id = :nom", nom=NOMINA)
    ejecutar_sql(motor, "UPDATE centros SET activo = false WHERE empresa_id = :c", c=EMPRESA_C)
    # Act
    cuerpo = {"codigo": "CC-1610", "nombre": "Nómina", "tipo": "ESPECIFICO",
              "area_id": str(ADMINISTRACION), **cambios}
    respuesta = _enviar(con_catalogo, "POST", f"{RUTA_C}/centros", cuerpo)
    # Assert: lo inactivo no recibe nada nuevo (decisión 120)
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_renombrar_centro_cambia_el_nombre_y_nada_mas(con_catalogo: TestClient) -> None:
    # Act
    ruta = f"{RUTA_C}/centros/CC-1600"
    respuesta = _enviar(con_catalogo, "PATCH", ruta, {"nombre": "Gerencia administrativa"})
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == {
        "codigo": "CC-1600", "nombre": "Gerencia administrativa", "codigo_superior": None,
        "tipo": "ESPECIFICO", "area_id": str(ADMINISTRACION), "activo": True,
        "recibe_de_reglas": True,
    }


def test_renombrar_centro_que_no_existe_devuelve_404(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _enviar(con_catalogo, "PATCH", f"{RUTA_C}/centros/CC-9999", {"nombre": "Otro"})
    # Assert
    mensaje = "No existe el centro CC-9999"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


@pytest.mark.parametrize(
    ("metodo", "ruta", "cuerpo"),
    [
        ("POST", "areas", {"codigo": "SOP", "nombre": "Soporte"}),
        ("PATCH", f"areas/{AREA_D}", {"nombre": "Tecnología"}),
        ("POST", "centros", {"codigo": "CC-1", "nombre": "TI", "tipo": "CEBE",
                             "area_id": str(AREA_D)}),
        ("PATCH", "centros/CC-1", {"nombre": "TI"}),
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
