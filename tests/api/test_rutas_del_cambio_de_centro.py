"""Un centro cambia de área, de superior y de tipo, pero no de código (12, 29, 81, 120 y 125)."""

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


def _crear_regla_de_servicios_generales(cliente: TestClient) -> None:
    regla = {
        "generico": "CC-1910", "cuenta": "5204", "mes_desde": 1,
        "pedazos": [{"porcentaje": "100", "centro": "CC-1600"}],
    }
    creada = cliente.post(
        f"{RUTA_C}/ejercicios/2027/reglas", json=regla, headers=encabezado_de(ANALISTA)
    )
    assert creada.status_code == 201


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
        "recibe_de_reglas": True,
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


@pytest.mark.parametrize(
    ("codigo", "tipo"),
    [
        ("CC-1910", "ESPECIFICO"),  # el genérico de la regla
        ("CC-1910", "INSTITUCIONAL"),
        ("CC-1910", "CEBE"),
        ("CC-1600", "GENERICO"),  # quien recibe de ella
        ("CC-1600", "CEBE"),
    ],
)
def test_cambiar_el_tipo_de_un_centro_de_una_regla_que_queda_mal_devuelve_422_y_la_nombra(
    con_catalogo: TestClient, codigo: str, tipo: str
) -> None:
    # Arrange
    _crear_regla_de_servicios_generales(con_catalogo)
    # Act
    respuesta = _cambiar(con_catalogo, codigo, {"tipo": tipo})
    # Assert: se corrige antes la regla, con una versión nueva (decisiones 12, 81 y 86)
    mensaje = (
        f"El centro {codigo} no pasa a {tipo}: sigue en la regla de CC-1910 en 5204 desde 1/2027"
    )
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_cambiar_el_tipo_del_generico_de_una_linea_devuelve_422_y_la_nombra(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(
        motor,
        "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id, generico)"
        " SELECT :c, id, '5204', 'Nube', :adm, 'CC-1910' FROM ejercicios"
        " WHERE empresa_id = :c AND anio = 2027",
        c=EMPRESA_C, adm=ADMINISTRACION,
    )
    # Act
    respuesta = _cambiar(con_catalogo, "CC-1910", {"tipo": "ESPECIFICO"})
    # Assert: sin genérico, la línea no sabe con qué regla partirse (decisión 29)
    mensaje = (
        "El centro CC-1910 no pasa a ESPECIFICO: sigue en la línea «Nube» de 5204 y ADM en 2027"
    )
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_cambiar_el_tipo_de_un_receptor_a_otro_que_recibe_lo_guarda(
    con_catalogo: TestClient,
) -> None:
    # Arrange
    _crear_regla_de_servicios_generales(con_catalogo)
    # Act
    respuesta = _cambiar(con_catalogo, "CC-1600", {"tipo": "INSTITUCIONAL"})
    # Assert: de una regla reciben los específicos y los institucionales (decisión 81)
    assert (respuesta.status_code, respuesta.json()["tipo"]) == (200, "INSTITUCIONAL")


def test_cambiar_el_tipo_de_un_generico_sin_regla_lo_guarda(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _cambiar(con_catalogo, "CC-1910", {"tipo": "ESPECIFICO"})
    # Assert
    assert (respuesta.status_code, respuesta.json()["tipo"]) == (200, "ESPECIFICO")
