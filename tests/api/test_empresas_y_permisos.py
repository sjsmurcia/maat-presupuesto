from datetime import date
from typing import Annotated, Any

import pytest
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import Engine
from sqlalchemy.orm import Session

from backend.app import app
from backend.empresas import fecha_de_hoy
from backend.errores import ErrorDeLaApi, responder_error
from backend.permisos import requiere_permiso
from tests.api.datos_de_prueba import (
    ANALISTA,
    AREA_D,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    ROL_DE_C,
    SEGUNDO_ANALISTA,
    crear_rol_propio,
    encabezado_de,
    ejecutar_sql,
)

SIN_EJERCICIOS = {"ejercicio_actual": None, "mes_abierto": None, "estado_presupuesto": None}

# Ninguna ruta pide todavía un permiso: esta app chica prueba la dependencia sola.
app_de_prueba = FastAPI()
app_de_prueba.add_exception_handler(ErrorDeLaApi, responder_error)


@app_de_prueba.get("/empresas/{empresa_id}/editar")
def editar(_sesion: Annotated[Session, Depends(requiere_permiso("catalogo.editar"))]) -> Any:
    return {"editado": True}


@pytest.fixture
def cliente_de_prueba(cliente: TestClient) -> TestClient:
    app_de_prueba.dependency_overrides = app.dependency_overrides  # la misma base y el mismo rol
    return TestClient(app_de_prueba)


def test_listar_empresas_del_analista_trae_su_rol_y_los_once_permisos(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get("/api/empresas", headers=encabezado_de(ANALISTA))
    # Assert
    assert respuesta.json() == [
        {
            "id": str(EMPRESA_C),
            "nombre": "Empresa C",
            "rol": {"codigo": "analista", "nombre": "Analista de presupuesto"},
            "permisos": [
                "catalogo.editar", "cierre.ejecutar", "presupuesto.ajustar",
                "presupuesto.aprobar", "presupuesto.editar", "presupuesto.ver",
                "real.cargar", "reglas.editar", "reportes.ver", "tablero.ver",
                "usuarios.editar",
            ],
            "areas": None,
            **SIN_EJERCICIOS,
        }
    ]


def test_listar_empresas_del_responsable_trae_sus_areas_y_solo_ver(cliente: TestClient) -> None:
    # Act
    empresas = cliente.get("/api/empresas", headers=encabezado_de(RESPONSABLE)).json()
    # Assert
    assert [(e["id"], e["permisos"], e["areas"]) for e in empresas] == [
        (str(EMPRESA_D), ["presupuesto.ver", "reportes.ver", "tablero.ver"], [str(AREA_D)])
    ]


def test_listar_empresas_con_un_rol_propio_trae_su_nombre_y_sus_permisos(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el segundo analista entra a C con un rol que creó C (Jira MP-1, comentario 10379)
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    ejecutar_sql(
        motor, "UPDATE accesos SET rol_id = :r WHERE usuario_id = :s", r=ROL_DE_C, s=SEGUNDO_ANALISTA
    )
    # Act
    empresas = cliente.get("/api/empresas", headers=encabezado_de(SEGUNDO_ANALISTA)).json()
    # Assert
    assert [(e["rol"], e["permisos"]) for e in empresas] == [
        ({"codigo": "auditor_de_c", "nombre": "Auditor de C"}, ["tablero.ver"])
    ]


def test_listar_empresas_sin_token_devuelve_401(cliente: TestClient) -> None:
    assert cliente.get("/api/empresas").status_code == 401


def _ejercicio_de_c_si_hoy_es(cliente: TestClient, hoy: date) -> dict[str, Any]:
    """Lo que dice GET /empresas del ejercicio de la empresa C, con el «hoy» que se pide."""
    app.dependency_overrides[fecha_de_hoy] = lambda: hoy
    empresa = cliente.get("/api/empresas", headers=encabezado_de(ANALISTA)).json()[0]
    return {clave: empresa[clave] for clave in SIN_EJERCICIOS}


def test_listar_empresas_con_el_ejercicio_del_anio_de_hoy_trae_su_mes_abierto_y_estado(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el ejercicio actual es el del año de hoy (decisión 61)
    ejecutar_sql(
        motor,
        "INSERT INTO ejercicios (empresa_id, anio, ultimo_mes_cerrado) VALUES (:c, 2027, 2)",
        c=EMPRESA_C,
    )
    # Act
    ejercicio = _ejercicio_de_c_si_hoy_es(cliente, date(2027, 3, 15))
    # Assert
    assert ejercicio == {
        "ejercicio_actual": 2027, "mes_abierto": 3, "estado_presupuesto": "BORRADOR"
    }


def test_listar_empresas_sin_ejercicio_del_anio_de_hoy_los_trae_en_null(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: hay un 2026, pero hoy ya es 2027
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2026)", c=EMPRESA_C)
    # Act
    ejercicio = _ejercicio_de_c_si_hoy_es(cliente, date(2027, 1, 10))
    # Assert
    assert ejercicio == SIN_EJERCICIOS


def test_listar_empresas_con_los_12_meses_cerrados_no_trae_mes_abierto(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(
        motor,
        "INSERT INTO ejercicios (empresa_id, anio, estado, aprobado_en, ultimo_mes_cerrado) "
        "VALUES (:c, 2027, 'APROBADO', now(), 12)",
        c=EMPRESA_C,
    )
    # Act
    ejercicio = _ejercicio_de_c_si_hoy_es(cliente, date(2027, 12, 31))
    # Assert
    assert ejercicio == {
        "ejercicio_actual": 2027, "mes_abierto": None, "estado_presupuesto": "APROBADO"
    }


def test_requiere_permiso_con_el_permiso_deja_pasar(cliente_de_prueba: TestClient) -> None:
    # Act
    respuesta = cliente_de_prueba.get(
        f"/empresas/{EMPRESA_C}/editar", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.json() == {"editado": True}


def test_requiere_permiso_sin_el_permiso_devuelve_403(cliente_de_prueba: TestClient) -> None:
    # Act: el responsable entra a su empresa, pero no puede editar el catálogo
    respuesta = cliente_de_prueba.get(
        f"/empresas/{EMPRESA_D}/editar", headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso catalogo.editar en esta empresa"}
