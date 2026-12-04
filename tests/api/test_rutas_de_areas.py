"""El catálogo de áreas de una empresa: leerlo solo pide acceso a la empresa (decisión 52)."""

import uuid

from fastapi.testclient import TestClient
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    AREA_D,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

AREA_ADMINISTRACION = uuid.UUID("00000000-0000-0000-0000-0000000000d4")
AREA_SOPORTE = uuid.UUID("00000000-0000-0000-0000-0000000000d5")


def _ruta(empresa: uuid.UUID = EMPRESA_D) -> str:
    return f"/api/empresas/{empresa}/areas"


def test_listar_areas_las_ordena_por_codigo_con_su_superior_y_si_esta_activa(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: D ya tiene TI; se suman Administración (inactiva) y Soporte, sub-área de TI
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id, activa) VALUES "
        "(:adm, :d, 'ADM', 'Administración', NULL, false), "
        "(:sop, :d, 'SOP', 'Soporte', :ti, true)",
        adm=AREA_ADMINISTRACION, sop=AREA_SOPORTE, ti=AREA_D, d=EMPRESA_D,
    )
    # Act: el responsable solo ve el presupuesto, y aun así lee el catálogo
    respuesta = cliente.get(_ruta(), headers=encabezado_de(RESPONSABLE))
    # Assert
    assert respuesta.json() == [
        {"id": str(AREA_ADMINISTRACION), "codigo": "ADM", "nombre": "Administración",
         "area_superior_id": None, "activa": False},
        {"id": str(AREA_SOPORTE), "codigo": "SOP", "nombre": "Soporte",
         "area_superior_id": str(AREA_D), "activa": True},
        {"id": str(AREA_D), "codigo": "TI", "nombre": "TI",
         "area_superior_id": None, "activa": True},
    ]


def test_listar_areas_de_una_empresa_sin_acceso_devuelve_404(cliente: TestClient) -> None:
    # Act: el analista es de C, no de D
    respuesta = cliente.get(_ruta(), headers=encabezado_de(ANALISTA))
    # Assert
    mensaje = f"No existe la empresa {EMPRESA_D}"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_listar_areas_sin_token_devuelve_401(cliente: TestClient) -> None:
    assert cliente.get(_ruta()).status_code == 401
