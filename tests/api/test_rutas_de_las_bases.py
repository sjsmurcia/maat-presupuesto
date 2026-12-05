"""Las bases de reparto y su lista por ejercicio (decisiones 44, 79, 83 y 87)."""

import uuid
from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
CENTROS = (
    ("CC-1600", "ESPECIFICO", True),
    ("CC-1700", "INSTITUCIONAL", True),
    ("CC-1800", "ESPECIFICO", False),
    ("CC-1900", "GENERICO", True),
)


@pytest.fixture
def con_centros(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un centro de cada clase en la empresa C y los ejercicios 2026 y 2027."""
    ejecutar_sql(
        motor, "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:ti, :c, 'TI', 'TI')",
        ti=TI, c=EMPRESA_C,
    )
    for codigo, tipo, activo in CENTROS:
        ejecutar_sql(
            motor,
            "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id, activo) "
            "VALUES (:c, :codigo, :codigo, :tipo, :ti, :activo)",
            c=EMPRESA_C, codigo=codigo, tipo=tipo, ti=TI, activo=activo,
        )
    ejecutar_sql(
        motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2026), (:c, 2027)",
        c=EMPRESA_C,
    )
    yield cliente


def _crear_base(cliente: TestClient, nombre: str, usuario: uuid.UUID = ANALISTA) -> Response:
    return cliente.post(
        f"/api/empresas/{EMPRESA_C}/bases", json={"nombre": nombre}, headers=encabezado_de(usuario)
    )


def _bases(
    cliente: TestClient, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C
) -> Response:
    return cliente.get(
        f"/api/empresas/{empresa}/bases", params={"anio": 2027}, headers=encabezado_de(usuario)
    )


def _empleados(cliente: TestClient) -> str:
    return _crear_base(cliente, "Empleados").json()["id"]


def _version(motor: Engine, base_id: str, anio: int, valor: str) -> None:
    """Una versión desde enero con un solo valor, armada como dueño de la base."""
    ejecutar_sql(
        motor,
        "WITH v AS (INSERT INTO bases_vigencias"
        " (empresa_id, base_id, ejercicio_id, mes_desde, creada_por)"
        " SELECT :c, :b, id, 1, :a FROM ejercicios WHERE empresa_id = :c AND anio = :anio"
        " RETURNING id)"
        " INSERT INTO bases_valores (vigencia_id, centro, empresa_id, valor)"
        " SELECT id, 'CC-1600', :c, :valor FROM v",
        c=EMPRESA_C, b=base_id, a=ANALISTA, anio=anio, valor=valor,
    )


def test_crear_base_responde_201_con_su_nombre(con_centros: TestClient) -> None:
    # Act
    respuesta = _crear_base(con_centros, "  Empleados ")
    # Assert
    assert respuesta.status_code == 201
    assert respuesta.json()["nombre"] == "Empleados"


def test_crear_base_con_un_nombre_repetido_devuelve_409(con_centros: TestClient) -> None:
    # Arrange
    _crear_base(con_centros, "Empleados")
    # Act
    respuesta = _crear_base(con_centros, "Empleados")
    # Assert
    mensaje = "Ya hay una base «Empleados» en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_listar_bases_trae_las_versiones_del_ejercicio(
    con_centros: TestClient, motor: Engine
) -> None:
    # Arrange: una base con una versión de 2026 y otra de 2027, y una base sin versiones
    base_id = _empleados(con_centros)
    _crear_base(con_centros, "Metros cuadrados")
    _version(motor, base_id, 2026, "8")
    _version(motor, base_id, 2027, "9")
    # Act
    bases = _bases(con_centros).json()
    # Assert
    assert [(base["nombre"], len(base["versiones"])) for base in bases] == [
        ("Empleados", 1), ("Metros cuadrados", 0),
    ]
    version = bases[0]["versiones"][0]
    assert (version["mes_desde"], version["creada_por"], version["reemplazada_en"]) == (
        1, "analista@ejemplo.edu", None,
    )
    assert version["valores"] == [{"destino": "CC-1600", "valor": "9"}]


def test_listar_bases_lo_puede_quien_ve_el_tablero(cliente: TestClient, motor: Engine) -> None:
    # Arrange: el responsable tiene tablero.ver, pero no reglas.editar (decisión 87)
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:d, 2027)", d=EMPRESA_D)
    # Act
    respuesta = _bases(cliente, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (200, [])


def test_crear_base_sin_reglas_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable no edita las bases (decisión 83)
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/bases", json={"nombre": "Empleados"},
        headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    mensaje = "Te falta el permiso reglas.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
