"""Un centro cambia de área, de superior y de tipo, pero no de código (decisiones 12, 120 y 125)."""

from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ADMINISTRACION,
    ANALISTA,
    EMPRESA_C,
    NOMINA,
    encabezado_de,
    ejecutar_sql,
)

RUTA_C = f"/api/empresas/{EMPRESA_C}"


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Administración con Nómina debajo, tres centros y el ejercicio 2027."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES"
        " (:adm, :c, 'ADM', 'Administración', NULL), (:nom, :c, 'NOM', 'Nómina', :adm)",
        adm=ADMINISTRACION, nom=NOMINA, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, codigo_superior, tipo, area_id) VALUES"
        " (:c, 'CC-1600', 'Gerencia', NULL, 'ESPECIFICO', :adm),"
        " (:c, 'CC-1610', 'Planillas', 'CC-1600', 'ESPECIFICO', :nom),"
        " (:c, 'CC-1910', 'Servicios generales', NULL, 'GENERICO', :adm)",
        c=EMPRESA_C, adm=ADMINISTRACION, nom=NOMINA,
    )
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2027)", c=EMPRESA_C)
    yield cliente


def _cambiar(cliente: TestClient, codigo: str, cuerpo: dict[str, Any]) -> Response:
    return cliente.patch(
        f"{RUTA_C}/centros/{codigo}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )


def test_cambiar_centro_de_area_de_superior_y_de_tipo_guarda_los_tres(
    con_catalogo: TestClient,
) -> None:
    # Act: pasa a la raíz, a Administración y a institucional
    cuerpo = {"codigo_superior": None, "area_id": str(ADMINISTRACION), "tipo": "INSTITUCIONAL"}
    respuesta = _cambiar(con_catalogo, "CC-1610", cuerpo)
    # Assert: el código y el nombre siguen
    assert respuesta.status_code == 200
    assert respuesta.json() == {
        "codigo": "CC-1610", "nombre": "Planillas", "codigo_superior": None,
        "tipo": "INSTITUCIONAL", "area_id": str(ADMINISTRACION), "activo": True,
    }


def test_cambiar_centro_sin_codigo_superior_en_el_cuerpo_no_lo_cambia(
    con_catalogo: TestClient,
) -> None:
    # Act
    respuesta = _cambiar(con_catalogo, "CC-1610", {"tipo": "INSTITUCIONAL"})
    # Assert
    assert respuesta.json()["codigo_superior"] == "CC-1600"


@pytest.mark.parametrize(
    ("codigo", "cuerpo", "mensaje"),
    [
        ("CC-1600", {"area_id": str(NOMINA)}, "El área NOM está inactiva"),
        ("CC-1600", {"codigo_superior": "CC-1610"},
         "El centro CC-1600 formaría un ciclo con sus superiores"),
        ("CC-1610", {"codigo_superior": "CC-9999"}, "El centro superior CC-9999 no existe"),
    ],
)
def test_cambiar_centro_a_lo_inactivo_o_en_un_ciclo_devuelve_422_y_no_lo_cambia(
    con_catalogo: TestClient, motor: Engine, codigo: str, cuerpo: dict[str, str], mensaje: str
) -> None:
    # Arrange
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE id = :nom", nom=NOMINA)
    # Act
    respuesta = _cambiar(con_catalogo, codigo, cuerpo)
    # Assert: lo inactivo no recibe nada nuevo (decisión 120), y el árbol llega a una raíz (8)
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})
    centros = con_catalogo.get(f"{RUTA_C}/centros", headers=encabezado_de(ANALISTA)).json()
    assert [(centro["codigo_superior"], centro["area_id"]) for centro in centros] == [
        (None, str(ADMINISTRACION)), ("CC-1600", str(NOMINA)), (None, str(ADMINISTRACION)),
    ]


@pytest.mark.parametrize("tipo", ["ESPECIFICO", "INSTITUCIONAL"])
def test_cambiar_el_tipo_de_un_generico_con_regla_devuelve_422(
    con_catalogo: TestClient, tipo: str
) -> None:
    # Arrange
    regla = {
        "generico": "CC-1910", "cuenta": "5204", "mes_desde": 1,
        "pedazos": [{"porcentaje": "100", "centro": "CC-1600"}],
    }
    creada = con_catalogo.post(
        f"{RUTA_C}/ejercicios/2027/reglas", json=regla, headers=encabezado_de(ANALISTA)
    )
    assert creada.status_code == 201
    # Act
    respuesta = _cambiar(con_catalogo, "CC-1910", {"tipo": tipo})
    # Assert: un específico o un institucional con regla es un error de catálogo (decisión 12)
    mensaje = f"Un CeCo {tipo} no puede tener regla de distribucion"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_cambiar_el_tipo_de_un_generico_sin_regla_lo_guarda(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _cambiar(con_catalogo, "CC-1910", {"tipo": "ESPECIFICO"})
    # Assert
    assert (respuesta.status_code, respuesta.json()["tipo"]) == (200, "ESPECIFICO")
