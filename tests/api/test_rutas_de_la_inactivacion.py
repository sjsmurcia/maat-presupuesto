"""Inactivar un área en vez de borrarla (decisiones 39 y 123)."""

import uuid
from collections.abc import Iterator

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

SOPORTE = uuid.UUID("00000000-0000-0000-0000-0000000000c4")
RUTA_C = f"/api/empresas/{EMPRESA_C}"


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Administración con Nómina debajo, Soporte sin nada, y sus centros."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES"
        " (:adm, :c, 'ADM', 'Administración', NULL), (:nom, :c, 'NOM', 'Nómina', :adm),"
        " (:sop, :c, 'SOP', 'Soporte', NULL)",
        adm=ADMINISTRACION, nom=NOMINA, sop=SOPORTE, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) VALUES"
        " (:c, 'CC-1600', 'Gerencia', 'ESPECIFICO', :adm),"
        " (:c, 'CC-1910', 'Servicios generales', 'GENERICO', :adm),"
        " (:c, 'CC-1700', 'Planillas', 'ESPECIFICO', :nom)",
        c=EMPRESA_C, adm=ADMINISTRACION, nom=NOMINA,
    )
    yield cliente


def _inactivar(
    cliente: TestClient, ruta: str, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/{ruta}/inactivar", headers=encabezado_de(usuario)
    )


# Áreas


def test_inactivar_area_sin_centros_ni_sub_areas_activos_la_deja_inactiva(
    con_catalogo: TestClient,
) -> None:
    # Act
    respuesta = _inactivar(con_catalogo, f"areas/{SOPORTE}")
    # Assert
    assert respuesta.status_code == 200
    assert (respuesta.json()["codigo"], respuesta.json()["activa"]) == ("SOP", False)


def test_inactivar_area_con_centros_y_sub_areas_activos_devuelve_409_y_los_nombra(
    con_catalogo: TestClient,
) -> None:
    # Act
    respuesta = _inactivar(con_catalogo, f"areas/{ADMINISTRACION}")
    # Assert: ningún centro queda recibiendo lo real en un área cerrada (decisiones 74 y 123)
    mensaje = (
        "El área ADM todavía tiene los centros activos CC-1600, CC-1910"
        " y las sub-áreas activas NOM"
    )
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})
    areas = con_catalogo.get(f"{RUTA_C}/areas", headers=encabezado_de(ANALISTA)).json()
    assert all(area["activa"] for area in areas)


def test_inactivar_area_de_otra_empresa_devuelve_404(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _inactivar(con_catalogo, f"areas/{AREA_D}")
    # Assert
    mensaje = f"No existe el área {AREA_D}"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_inactivar_area_sin_catalogo_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _inactivar(cliente, f"areas/{AREA_D}", usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
