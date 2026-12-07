"""El árbol de centros de una empresa: leerlo solo pide acceso a la empresa (decisión 52)."""

import uuid

from fastapi.testclient import TestClient
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    AREA_D,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
    sembrar_un_responsable_en_c,
)


def _ruta(empresa: uuid.UUID = EMPRESA_D) -> str:
    return f"/api/empresas/{empresa}/centros"


def _sembrar_centros_de_d(motor: Engine) -> None:
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, codigo_superior, tipo, area_id, activo)"
        " VALUES (:d, 'CC-1600', 'Tecnología', NULL, 'ESPECIFICO', :ti, true),"
        " (:d, 'CC-1920', 'Nube compartida', 'CC-1600', 'GENERICO', :ti, false),"
        " (:d, 'CB-0100', 'Ventas', NULL, 'CEBE', :ti, true)",
        d=EMPRESA_D, ti=AREA_D,
    )


def test_listar_centros_los_ordena_por_codigo_con_su_tipo_su_area_y_su_superior(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    _sembrar_centros_de_d(motor)
    # Act: el responsable solo ve el presupuesto, y aun así lee el catálogo
    respuesta = cliente.get(_ruta(), headers=encabezado_de(RESPONSABLE))
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == [
        {"codigo": "CB-0100", "nombre": "Ventas", "codigo_superior": None,
         "tipo": "CEBE", "area_id": str(AREA_D), "activo": True, "recibe_de_reglas": False},
        {"codigo": "CC-1600", "nombre": "Tecnología", "codigo_superior": None,
         "tipo": "ESPECIFICO", "area_id": str(AREA_D), "activo": True, "recibe_de_reglas": True},
        {"codigo": "CC-1920", "nombre": "Nube compartida", "codigo_superior": "CC-1600",
         "tipo": "GENERICO", "area_id": str(AREA_D), "activo": False,
         "recibe_de_reglas": False},
    ]


def test_listar_centros_dice_si_cada_uno_recibe_de_una_regla(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: reciben los específicos y los institucionales activos (decisiones 81 y 86)
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, codigo_superior, tipo, area_id, activo)"
        " VALUES (:d, 'CC-1000', 'Rectoría', NULL, 'ESPECIFICO', :ti, true),"
        " (:d, 'CC-1100', 'Archivo', NULL, 'ESPECIFICO', :ti, false),"
        " (:d, 'CC-1910', 'Servicios generales', NULL, 'GENERICO', :ti, true),"
        " (:d, 'CC-1990', 'Institucional', NULL, 'INSTITUCIONAL', :ti, true),"
        " (:d, 'CB-0100', 'Ventas', NULL, 'CEBE', :ti, true)",
        d=EMPRESA_D, ti=AREA_D,
    )
    # Act
    respuesta = cliente.get(_ruta(), headers=encabezado_de(RESPONSABLE))
    # Assert
    assert {centro["codigo"]: centro["recibe_de_reglas"] for centro in respuesta.json()} == {
        "CB-0100": False, "CC-1000": True, "CC-1100": False, "CC-1910": False, "CC-1990": True,
    }


def test_listar_centros_de_la_empresa_no_trae_los_de_otra(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: la empresa C tiene su CC-2600 y la D, los suyos
    _sembrar_centros_de_d(motor)
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = cliente.get(_ruta(EMPRESA_C), headers=encabezado_de(ANALISTA))
    # Assert
    assert [centro["codigo"] for centro in respuesta.json()] == ["CC-2600"]


def test_listar_centros_de_una_empresa_sin_acceso_devuelve_404(cliente: TestClient) -> None:
    # Act: el analista es de C, no de D
    respuesta = cliente.get(_ruta(), headers=encabezado_de(ANALISTA))
    # Assert
    mensaje = f"No existe la empresa {EMPRESA_D}"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_listar_centros_sin_token_devuelve_401(cliente: TestClient) -> None:
    assert cliente.get(_ruta()).status_code == 401
