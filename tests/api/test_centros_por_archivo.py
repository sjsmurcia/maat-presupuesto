"""Los centros por archivo: plantilla, vista previa y todo o nada (decisiones 39, 40, 49 y 120)."""

import io
import uuid
from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from openpyxl import load_workbook
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ADMINISTRACION,
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    NOMINA,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)


@pytest.fixture
def con_areas(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """La empresa C con Administración y su sub-área Nómina, y sin centros."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES"
        " (:adm, :c, 'ADM', 'Administración', NULL), (:nom, :c, 'NOM', 'Nómina', :adm)",
        adm=ADMINISTRACION, nom=NOMINA, c=EMPRESA_C,
    )
    yield cliente


def _csv(*filas: str) -> bytes:
    return "\n".join(["codigo,nombre,superior,tipo,area", *filas]).encode("utf-8")


def _subir(
    cliente: TestClient, ruta: str, contenido: bytes, usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/centros/{ruta}",
        files={"archivo": ("centros.csv", contenido, "text/csv")}, headers=encabezado_de(usuario),
    )


def _centros_de_c(cliente: TestClient) -> list[str]:
    respuesta = cliente.get(f"/api/empresas/{EMPRESA_C}/centros", headers=encabezado_de(ANALISTA))
    return [centro["codigo"] for centro in respuesta.json()]


def test_descargar_la_plantilla_de_centros_trae_solo_el_encabezado(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_C}/centros/plantilla", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.status_code == 200
    hoja = load_workbook(io.BytesIO(respuesta.content)).active
    assert list(hoja.iter_rows(values_only=True)) == [
        ("codigo", "nombre", "superior", "tipo", "area")
    ]


def test_importar_centros_guarda_cada_uno_con_su_tipo_su_area_y_su_superior(
    con_areas: TestClient,
) -> None:
    # Act: el área va por su código, y Soporte viene antes que su centro superior
    respuesta = _subir(con_areas, "archivo", _csv(
        "CC-1610,Soporte,CC-1600,ESPECIFICO,NOM", "CC-1600,Administración,,ESPECIFICO,ADM",
        "CC-1910,Servicios Generales,,GENERICO,ADM",
    ))
    # Assert
    assert respuesta.status_code == 201
    assert respuesta.json() == [
        {"codigo": "CC-1600", "nombre": "Administración", "codigo_superior": None,
         "tipo": "ESPECIFICO", "area_id": str(ADMINISTRACION), "activo": True,
         "recibe_de_reglas": True},
        {"codigo": "CC-1610", "nombre": "Soporte", "codigo_superior": "CC-1600",
         "tipo": "ESPECIFICO", "area_id": str(NOMINA), "activo": True,
         "recibe_de_reglas": True},
        {"codigo": "CC-1910", "nombre": "Servicios Generales", "codigo_superior": None,
         "tipo": "GENERICO", "area_id": str(ADMINISTRACION), "activo": True,
         "recibe_de_reglas": False},
    ]
    assert _centros_de_c(con_areas) == ["CC-1600", "CC-1610", "CC-1910"]


def test_importar_centros_con_un_error_no_guarda_ninguno(con_areas: TestClient) -> None:
    # Act: los errores del dominio y los de las celdas salen juntos, en el orden de las filas
    respuesta = _subir(con_areas, "archivo", _csv(
        "CC-1600,Administración,,ESPECIFICO,ADM", "CC-1700,Ventas,,COSTO,ADM",
        "CC-1800,Bodega,,ESPECIFICO,XYZ", "CC-1900,Gerencia,,,ADM",
    ))
    # Assert
    assert respuesta.status_code == 422
    errores = respuesta.json()["errores"]
    assert [error["fila"] for error in errores] == [3, 4, 5]
    assert "tipo «COSTO» no existe" in errores[0]["mensaje"]
    assert "área XYZ no existe" in errores[1]["mensaje"]
    assert errores[2]["mensaje"] == "Falta el tipo"
    assert _centros_de_c(con_areas) == []


def test_importar_centros_que_ya_existen_es_error_de_su_fila(con_areas: TestClient) -> None:
    # Arrange
    _subir(con_areas, "archivo", _csv("CC-1600,Administración,,ESPECIFICO,ADM"))
    # Act: el archivo no cambia lo que ya existe
    respuesta = _subir(con_areas, "archivo", _csv(
        "CC-1700,Nómina,,ESPECIFICO,NOM", "CC-1600,Otro nombre,,GENERICO,ADM",
    ))
    # Assert
    assert respuesta.status_code == 422
    assert [error["fila"] for error in respuesta.json()["errores"]] == [3]
    assert _centros_de_c(con_areas) == ["CC-1600"]


def test_importar_centros_en_lo_inactivo_es_error_de_su_fila(
    con_areas: TestClient, motor: Engine
) -> None:
    # Arrange: Nómina y el centro CC-1600 quedan inactivos
    _subir(con_areas, "archivo", _csv("CC-1600,Administración,,ESPECIFICO,ADM"))
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE id = :nom", nom=NOMINA)
    ejecutar_sql(
        motor, "UPDATE centros SET activo = false WHERE empresa_id = :c AND codigo = 'CC-1600'",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _subir(con_areas, "archivo", _csv(
        "CC-1610,Soporte,CC-1600,ESPECIFICO,ADM", "CC-1700,Nómina,,ESPECIFICO,NOM",
    ))
    # Assert: lo inactivo no recibe nada nuevo (decisión 120)
    assert respuesta.status_code == 422
    errores = respuesta.json()["errores"]
    assert [error["fila"] for error in errores] == [2, 3]
    assert "superior CC-1600 está inactivo" in errores[0]["mensaje"]
    assert "área NOM está inactiva" in errores[1]["mensaje"]


def test_ver_vista_previa_de_centros_muestra_las_filas_y_los_errores_sin_guardar(
    con_areas: TestClient,
) -> None:
    # Act
    respuesta = _subir(con_areas, "vista-previa", _csv(
        "CC-1600,Administración,,ESPECIFICO,ADM", "CB-0100,Ventas,,CEBE,VTA",
    ))
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json()["centros"] == [
        {"codigo": "CC-1600", "nombre": "Administración", "superior": None,
         "tipo": "ESPECIFICO", "area": "ADM"},
        {"codigo": "CB-0100", "nombre": "Ventas", "superior": None, "tipo": "CEBE", "area": "VTA"},
    ]
    assert [error["fila"] for error in respuesta.json()["errores"]] == [3]
    assert _centros_de_c(con_areas) == []


def test_importar_centros_sin_catalogo_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _subir(
        cliente, "archivo", _csv("CC-1600,TI,,ESPECIFICO,TI"), usuario=RESPONSABLE,
        empresa=EMPRESA_D,
    )
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
