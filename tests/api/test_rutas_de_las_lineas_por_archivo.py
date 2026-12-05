"""Las líneas del presupuesto por archivo: la vista previa y la importación (35 y 40)."""

import uuid
from collections.abc import Iterator, Sequence

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.archivo_del_presupuesto import COLUMNAS
from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
VENTAS = uuid.UUID("00000000-0000-0000-0000-0000000000c4")
CIEN = ("100.00",) * 12


@pytest.fixture
def con_borrador(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Dos áreas en C, un genérico de TI y el ejercicio 2027 en borrador."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES"
        " (:ti, :c, 'TI', 'Tecnología'), (:vta, :c, 'VTA', 'Ventas')",
        ti=TI, vta=VENTAS, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id)"
        " VALUES (:c, 'CC-1920', 'Nube compartida', 'GENERICO', :ti)",
        c=EMPRESA_C, ti=TI,
    )
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2027)", c=EMPRESA_C)
    yield cliente


def _fila(
    descripcion: str = "Licencias de diseño", cuenta: str = "5204", responsable: str = "TI",
    generico: str = "", montos: Sequence[str] = CIEN,
) -> str:
    return ",".join([cuenta, descripcion, responsable, generico, *montos])


def _csv(*filas: str) -> bytes:
    return "\n".join([",".join(COLUMNAS), *filas]).encode("utf-8")


def _subir(
    cliente: TestClient, ruta: str, contenido: bytes, usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/ejercicios/2027/lineas{ruta}",
        files={"archivo": ("presupuesto.csv", contenido, "application/octet-stream")},
        headers=encabezado_de(usuario),
    )


def _contar_lineas(motor: Engine) -> int:
    consulta = text("SELECT count(*) FROM lineas WHERE empresa_id = :c")
    with motor.connect() as conexion:
        return conexion.scalar(consulta, {"c": EMPRESA_C})


def _dejar_al_analista_solo_con_ti(motor: Engine) -> None:
    """Su acceso pasa a tener un área: ve esa y sus sub-áreas (decisión 52)."""
    ejecutar_sql(
        motor,
        "INSERT INTO accesos_areas (acceso_id, empresa_id, area_id)"
        " SELECT id, :c, :ti FROM accesos WHERE usuario_id = :a AND empresa_id = :c",
        c=EMPRESA_C, ti=TI, a=ANALISTA,
    )


def test_vista_previa_de_las_lineas_cuenta_las_que_entran_y_su_total(
    con_borrador: TestClient,
) -> None:
    # Arrange: la segunda es un gasto compartido de Ventas (decisión 29)
    contenido = _csv(_fila(), _fila("Nube", responsable="VTA", generico="CC-1920"))
    # Act
    respuesta = _subir(con_borrador, "/vista-previa", contenido)
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == {"lineas": 2, "total": "2400.00", "errores": []}


def test_vista_previa_de_las_lineas_junta_los_errores_de_las_celdas_y_los_del_dominio(
    con_borrador: TestClient,
) -> None:
    # Arrange: la fila 2 tiene un monto que no se lee y la 3 una cuenta inactiva
    contenido = _csv(
        _fila(montos=("diez",) * 12), _fila("Fax", cuenta="5299"), _fila("Otra"),
    )
    # Act
    vista = _subir(con_borrador, "/vista-previa", contenido).json()
    # Assert: los errores van en el orden de las filas
    errores = vista["errores"]
    assert [error["fila"] for error in errores] == [2, 3]
    assert errores[0]["mensaje"] == "El monto de enero «diez» no es un número"
    assert "La cuenta 5299 no recibe presupuesto" in errores[1]["mensaje"]
    assert (vista["lineas"], vista["total"]) == (1, "1200.00")


def test_vista_previa_de_las_lineas_no_guarda_nada(con_borrador: TestClient, motor: Engine) -> None:
    # Act
    _subir(con_borrador, "/vista-previa", _csv(_fila()))
    # Assert
    assert _contar_lineas(motor) == 0


def test_vista_previa_de_las_lineas_con_un_generico_inactivo_es_error_de_su_fila(
    con_borrador: TestClient, motor: Engine
) -> None:
    # Arrange: un centro inactivo no recibe (decisiones 74 y 86)
    ejecutar_sql(motor, "UPDATE centros SET activo = false WHERE empresa_id = :c", c=EMPRESA_C)
    # Act
    vista = _subir(con_borrador, "/vista-previa", _csv(_fila(generico="CC-1920"))).json()
    # Assert
    assert [error["fila"] for error in vista["errores"]] == [2]
    assert "El centro CC-1920 no es un genérico activo" in vista["errores"][0]["mensaje"]


def test_vista_previa_de_las_lineas_de_un_area_que_no_es_del_usuario_es_error_de_su_fila(
    con_borrador: TestClient, motor: Engine
) -> None:
    # Arrange
    _dejar_al_analista_solo_con_ti(motor)
    # Act
    vista = _subir(con_borrador, "/vista-previa", _csv(_fila(responsable="VTA"), _fila())).json()
    # Assert
    assert vista["errores"] == [{"fila": 2, "mensaje": "El área VTA no es de tus áreas"}]
    assert vista["lineas"] == 1


@pytest.mark.parametrize("ruta", ["/vista-previa"])
def test_importar_lineas_en_un_ejercicio_aprobado_devuelve_409(
    con_borrador: TestClient, motor: Engine, ruta: str
) -> None:
    # Arrange: solo se importa mientras el ejercicio está en borrador (decisión 35)
    ejecutar_sql(
        motor,
        "UPDATE ejercicios SET estado = 'APROBADO', aprobado_en = now() WHERE empresa_id = :c",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _subir(con_borrador, ruta, _csv(_fila()))
    # Assert
    mensaje = "El ejercicio 2027 ya está aprobado: lo que cambie entra como ajuste"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


@pytest.mark.parametrize("ruta", ["/vista-previa"])
def test_importar_lineas_sin_el_permiso_devuelve_403(cliente: TestClient, ruta: str) -> None:
    # Act: el responsable solo ve el presupuesto (decisión 52)
    respuesta = _subir(cliente, ruta, _csv(_fila()), usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso presupuesto.editar en esta empresa"}
