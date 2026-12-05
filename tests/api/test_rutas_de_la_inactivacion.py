"""Inactivar un área o un centro en vez de borrarlo (decisiones 39, 123 y 124)."""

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
    cerrar_hasta,
    encabezado_de,
    ejecutar_sql,
)

SOPORTE = uuid.UUID("00000000-0000-0000-0000-0000000000c4")
RUTA_C = f"/api/empresas/{EMPRESA_C}"


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Administración con Nómina debajo, Soporte sin nada, sus centros y el ejercicio 2027."""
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
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2027)", c=EMPRESA_C)
    yield cliente


def _inactivar(
    cliente: TestClient, ruta: str, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/{ruta}/inactivar", headers=encabezado_de(usuario)
    )


def _crear_regla(cliente: TestClient, mes_desde: int, receptor: str) -> None:
    regla: dict[str, Any] = {
        "generico": "CC-1910", "cuenta": "5204", "mes_desde": mes_desde,
        "pedazos": [{"porcentaje": "100", "centro": receptor}],
    }
    respuesta = cliente.post(
        f"{RUTA_C}/ejercicios/2027/reglas", json=regla, headers=encabezado_de(ANALISTA)
    )
    assert respuesta.status_code == 201


def _crear_base(cliente: TestClient, vigencias: dict[int, list[str]]) -> str:
    """La base «Empleados» de 2027 con sus centros desde cada mes."""
    encabezado = encabezado_de(ANALISTA)
    base = cliente.post(f"{RUTA_C}/bases", json={"nombre": "Empleados"}, headers=encabezado)
    for mes_desde, centros in vigencias.items():
        valores = [{"destino": centro, "valor": "3"} for centro in centros]
        vigencia = {"mes_desde": mes_desde, "valores": valores}
        ruta = f"{RUTA_C}/ejercicios/2027/bases/{base.json()['id']}/vigencias"
        assert cliente.post(ruta, json=vigencia, headers=encabezado).status_code == 201
    return base.json()["id"]


def _crear_regla_por_la_base(
    cliente: TestClient, base_id: str, destinos: list[str] | None = None
) -> None:
    """Sin destinos, por toda la base; con destinos, solo por esos (decisión 80)."""
    pedazo = {
        "porcentaje": "100", "base_id": base_id, "toda_la_base": destinos is None,
        "destinos": destinos or [],
    }
    regla = {"generico": "CC-1910", "cuenta": "5204", "mes_desde": 1, "pedazos": [pedazo]}
    respuesta = cliente.post(
        f"{RUTA_C}/ejercicios/2027/reglas", json=regla, headers=encabezado_de(ANALISTA)
    )
    assert respuesta.status_code == 201


def _agregar_linea_de_la_nube(motor: Engine) -> None:
    ejecutar_sql(
        motor,
        "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id, generico)"
        " SELECT :c, id, '5204', 'Nube', :adm, 'CC-1910' FROM ejercicios"
        " WHERE empresa_id = :c AND anio = 2027",
        c=EMPRESA_C, adm=ADMINISTRACION,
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


# Centros


def test_inactivar_centro_sin_reglas_ni_lineas_lo_deja_inactivo(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1700")
    # Assert
    assert respuesta.status_code == 200
    assert (respuesta.json()["codigo"], respuesta.json()["activo"]) == ("CC-1700", False)


@pytest.mark.parametrize("codigo", ["CC-1600", "CC-1910"], ids=["receptor", "generico"])
def test_inactivar_centro_en_una_regla_por_aplicar_devuelve_409_y_la_nombra(
    con_catalogo: TestClient, codigo: str
) -> None:
    # Arrange
    _crear_regla(con_catalogo, 1, "CC-1600")
    # Act
    respuesta = _inactivar(con_catalogo, f"centros/{codigo}")
    # Assert: se corrige antes con una versión nueva sin él (decisiones 86 y 124)
    mensaje = f"El centro {codigo} sigue en la regla de CC-1910 en 5204 desde 1/2027"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_inactivar_centro_que_recibe_por_toda_la_base_devuelve_409_y_nombra_la_base(
    con_catalogo: TestClient,
) -> None:
    # Arrange
    _crear_regla_por_la_base(con_catalogo, _crear_base(con_catalogo, {1: ["CC-1700"]}))
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1700")
    # Assert: con toda la base recibe sin estar escrito en la regla (decisión 80)
    mensaje = (
        "El centro CC-1700 sigue en la regla de CC-1910 en 5204 desde 1/2027"
        " por la base «Empleados»"
    )
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_inactivar_centro_que_solo_estaba_en_la_base_de_meses_cerrados_lo_deja_inactivo(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: desde abril la base ya no lo tiene, y enero a marzo están cerrados
    base = _crear_base(con_catalogo, {1: ["CC-1700"], 4: ["CC-1600"]})
    _crear_regla_por_la_base(con_catalogo, base)
    cerrar_hasta(motor, 3)
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1700")
    # Assert: la versión de enero de la base ya no se aplica (decisiones 21 y 124)
    assert respuesta.status_code == 200


def test_inactivar_centro_de_una_base_que_la_regla_usa_con_otros_destinos_lo_deja_inactivo(
    con_catalogo: TestClient,
) -> None:
    # Arrange: la regla reparte solo a CC-1600, aunque la base también tenga a CC-1700
    base = _crear_base(con_catalogo, {1: ["CC-1600", "CC-1700"]})
    _crear_regla_por_la_base(con_catalogo, base, destinos=["CC-1600"])
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1700")
    # Assert: con algunos destinos, uno nuevo de la base no recibe (decisión 80)
    assert respuesta.status_code == 200


def test_inactivar_centro_con_sub_centros_activos_devuelve_409_y_los_nombra(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(
        motor,
        "UPDATE centros SET codigo_superior = 'CC-1600'"
        " WHERE empresa_id = :c AND codigo = 'CC-1700'",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1600")
    # Assert: el árbol se cierra de abajo hacia arriba (decisión 123)
    mensaje = "El centro CC-1600 todavía tiene los sub-centros activos CC-1700"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_inactivar_centro_que_solo_estaba_en_meses_cerrados_lo_deja_inactivo(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: desde abril la regla ya no le reparte, y enero a marzo están cerrados
    _crear_regla(con_catalogo, 1, "CC-1600")
    _crear_regla(con_catalogo, 4, "CC-1700")
    cerrar_hasta(motor, 3)
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1600")
    # Assert: la versión de enero sigue vigente, pero ya no se aplica (decisiones 21 y 124)
    assert respuesta.status_code == 200


def test_inactivar_centro_generico_de_una_linea_devuelve_409_y_la_nombra(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _agregar_linea_de_la_nube(motor)
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1910")
    # Assert
    mensaje = "El centro CC-1910 sigue en la línea «Nube» de 5204 y ADM en 2027"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_inactivar_centro_generico_de_una_linea_de_un_ejercicio_cerrado_lo_deja_inactivo(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _agregar_linea_de_la_nube(motor)
    cerrar_hasta(motor, 12)
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-1910")
    # Assert: los meses cerrados salen de su foto (decisión 21)
    assert respuesta.status_code == 200


def test_inactivar_centro_que_no_existe_devuelve_404(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _inactivar(con_catalogo, "centros/CC-9999")
    # Assert
    mensaje = "No existe el centro CC-9999"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


@pytest.mark.parametrize("ruta", [f"areas/{AREA_D}", "centros/CC-1"])
def test_inactivar_sin_catalogo_editar_devuelve_403(cliente: TestClient, ruta: str) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _inactivar(cliente, ruta, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
