"""Las reglas de distribución por versiones (decisiones 12, 13, 42, 43, 79, 81 y 84 a 86)."""

import uuid
from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.bases import NO_RECIBE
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
    ("CC-1950", "GENERICO", False),
)
NO_SE_REPARTE = "no se reparte: tiene que ser de gasto o de costo, de detalle y activa"


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un centro de cada clase, una cuenta de ingreso y el ejercicio 2027 en la empresa C."""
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
        motor,
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle) "
        "VALUES (:c, '4101', 'Ventas', 'INGRESO', true)",
        c=EMPRESA_C,
    )
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2027)", c=EMPRESA_C)
    yield cliente


def _regla(**cambios: Any) -> dict[str, Any]:
    """La nube del genérico: un fijo y el resto en dos pedazos que van enteros (13 y 43)."""
    regla = {
        "generico": "CC-1900", "cuenta": "5204", "mes_desde": 3,
        "fijos": [{"centro": "CC-1700", "monto": "100.00"}],
        "pedazos": [
            {"porcentaje": "60", "centro": "CC-1600"}, {"porcentaje": "40", "centro": "CC-1700"},
        ],
    }
    return {**regla, **cambios}


def _crear_regla(
    cliente: TestClient, regla: dict[str, Any], usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/ejercicios/2027/reglas", json=regla,
        headers=encabezado_de(usuario),
    )


def _vigentes_y_todas(motor: Engine) -> tuple[int, int]:
    with motor.connect() as conexion:
        fila = conexion.execute(
            text("SELECT count(*) FILTER (WHERE reemplazada_en IS NULL), count(*) FROM reglas")
        ).one()
    return fila[0], fila[1]


def test_crear_regla_guarda_sus_fijos_y_sus_pedazos(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _crear_regla(con_catalogo, _regla())
    # Assert
    regla = respuesta.json()
    assert respuesta.status_code == 201
    assert (regla["generico"], regla["cuenta"], regla["mes_desde"], regla["creada_por"]) == (
        "CC-1900", "5204", 3, "analista@ejemplo.edu",
    )
    assert regla["reemplazada_en"] is None
    assert regla["fijos"] == [{"centro": "CC-1700", "monto": "100.00"}]
    assert regla["pedazos"] == _regla()["pedazos"]


def test_crear_regla_del_mismo_mes_deja_la_anterior_como_reemplazada(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _crear_regla(con_catalogo, _regla())
    # Act: cambiar el fijo es una versión nueva (decisiones 78 y 79)
    _crear_regla(con_catalogo, _regla(fijos=[{"centro": "CC-1700", "monto": "150.00"}]))
    # Assert
    assert _vigentes_y_todas(motor) == (1, 2)


def test_crear_regla_de_un_mes_anterior_no_toca_las_siguientes(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _crear_regla(con_catalogo, _regla(mes_desde=9))
    # Act: la de julio vale hasta agosto (decisión 84)
    _crear_regla(con_catalogo, _regla(mes_desde=7))
    # Assert
    assert _vigentes_y_todas(motor) == (2, 2)


@pytest.mark.parametrize(
    ("cambios", "mensaje"),
    [
        ({"generico": "CC-1600"}, "El centro CC-1600 no es un genérico activo de esta empresa"),
        ({"generico": "CC-1950"}, "El centro CC-1950 no es un genérico activo de esta empresa"),
        ({"cuenta": "9999"}, "La cuenta 9999 no está en el catálogo"),
        ({"cuenta": "4101"}, f"La cuenta 4101 {NO_SE_REPARTE}"),
        ({"cuenta": "5"}, f"La cuenta 5 {NO_SE_REPARTE}"),
        ({"cuenta": "5299"}, f"La cuenta 5299 {NO_SE_REPARTE}"),
        ({"fijos": [{"centro": "CC-1900", "monto": "1.00"}]}, f"El centro CC-1900 {NO_RECIBE}"),
        (
            {"pedazos": [{"porcentaje": "100", "centro": "CC-1800"}]},
            "El centro CC-1800 no existe o está inactivo",
        ),
    ],
)
def test_crear_regla_con_un_centro_o_una_cuenta_que_no_sirve_devuelve_422(
    con_catalogo: TestClient, cambios: dict[str, Any], mensaje: str
) -> None:
    # Act
    respuesta = _crear_regla(con_catalogo, _regla(**cambios))
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


@pytest.mark.parametrize(
    ("cambios", "mensaje"),
    [
        ({"pedazos": []}, "La regla necesita al menos un pedazo"),
        (
            {"pedazos": [{"porcentaje": "90", "centro": "CC-1600"}]},
            "Los porcentajes tienen que sumar 100 y suman 90",
        ),
        (
            {"fijos": [{"centro": "CC-1700", "monto": "1"}, {"centro": "CC-1700", "monto": "2"}]},
            "Un Centro de Costo Repetido en los fijos",
        ),
        (
            {"fijos": [{"centro": "CC-1700", "monto": "1.005"}]},
            "El monto fijo de CC-1700 no puede tener mas de 2 decimales",
        ),
    ],
)
def test_crear_regla_con_la_estructura_mal_devuelve_422_con_el_mensaje_del_dominio(
    con_catalogo: TestClient, cambios: dict[str, Any], mensaje: str
) -> None:
    # Act: la estructura la valida validar_regla, la misma del cierre
    respuesta = _crear_regla(con_catalogo, _regla(**cambios))
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_regla_sin_reglas_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable no edita las reglas (decisión 83)
    respuesta = _crear_regla(cliente, _regla(), usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso reglas.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
