"""Las áreas por archivo: plantilla, vista previa y todo o nada (decisiones 39, 40, 49 y 120)."""

import io
import uuid

from fastapi.testclient import TestClient
from httpx import Response
from openpyxl import load_workbook
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

XLSX = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"


def _csv(*filas: str) -> bytes:
    return "\n".join(["codigo,nombre,superior", *filas]).encode("utf-8")


def _subir(
    cliente: TestClient, ruta: str, contenido: bytes, usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/areas/{ruta}",
        files={"archivo": ("areas.csv", contenido, "text/csv")}, headers=encabezado_de(usuario),
    )


def _areas_de_c(cliente: TestClient) -> list[str]:
    respuesta = cliente.get(f"/api/empresas/{EMPRESA_C}/areas", headers=encabezado_de(ANALISTA))
    return [area["codigo"] for area in respuesta.json()]


def test_descargar_la_plantilla_de_areas_trae_solo_el_encabezado(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_C}/areas/plantilla", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert (respuesta.status_code, respuesta.headers["content-type"]) == (200, XLSX)
    hoja = load_workbook(io.BytesIO(respuesta.content)).active
    assert list(hoja.iter_rows(values_only=True)) == [("codigo", "nombre", "superior")]


def test_importar_areas_guarda_cada_una_activa_y_con_su_superior(cliente: TestClient) -> None:
    # Act: Soporte viene antes que su área superior
    respuesta = _subir(
        cliente, "archivo", _csv("SOP,Soporte,TI", "TI,Tecnología,", "ADM,Administración,")
    )
    # Assert
    assert respuesta.status_code == 201
    por_codigo = {area["codigo"]: area for area in respuesta.json()}
    assert list(por_codigo) == ["ADM", "SOP", "TI"]
    assert por_codigo["SOP"]["area_superior_id"] == por_codigo["TI"]["id"]
    assert [por_codigo[c]["area_superior_id"] for c in ("ADM", "TI")] == [None, None]
    assert all(area["activa"] for area in respuesta.json())
    assert _areas_de_c(cliente) == ["ADM", "SOP", "TI"]


def test_importar_areas_con_un_error_no_guarda_ninguna(cliente: TestClient) -> None:
    # Act: los errores del dominio y los de las celdas salen juntos, en el orden de las filas
    respuesta = _subir(
        cliente, "archivo", _csv("TI,Tecnología,", "SOP,Soporte,XYZ", "ADM,,", "TI,Sistemas,")
    )
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json()["mensaje"] == "El archivo tiene 3 filas con error: no se cargó nada"
    errores = respuesta.json()["errores"]
    assert [error["fila"] for error in errores] == [3, 4, 5]
    assert "superior XYZ no existe" in errores[0]["mensaje"]
    assert errores[1]["mensaje"] == "Falta el nombre"
    assert "TI está repetida" in errores[2]["mensaje"]
    assert _areas_de_c(cliente) == []


def test_importar_areas_que_ya_existen_es_error_de_su_fila(cliente: TestClient) -> None:
    # Arrange
    _subir(cliente, "archivo", _csv("TI,Tecnología,"))
    # Act: el archivo no cambia lo que ya existe
    respuesta = _subir(cliente, "archivo", _csv("COM,Comercial,", "TI,Sistemas,"))
    # Assert
    assert respuesta.status_code == 422
    assert [error["fila"] for error in respuesta.json()["errores"]] == [3]
    assert _areas_de_c(cliente) == ["TI"]


def test_importar_areas_bajo_una_superior_inactiva_es_error_de_su_fila(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el código y el nombre de un área inactiva siguen ocupados
    _subir(cliente, "archivo", _csv("TI,Tecnología,"))
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE empresa_id = :c", c=EMPRESA_C)
    # Act
    respuesta = _subir(cliente, "archivo", _csv("SOP,Soporte,TI", "SIS,Tecnología,"))
    # Assert: lo inactivo no recibe nada nuevo (decisión 120)
    assert respuesta.status_code == 422
    errores = respuesta.json()["errores"]
    assert [error["fila"] for error in errores] == [2, 3]
    assert "superior TI está inactiva" in errores[0]["mensaje"]
    assert "«Tecnología» ya es de otra área" in errores[1]["mensaje"]


def test_ver_vista_previa_de_areas_muestra_las_filas_y_los_errores_sin_guardar(
    cliente: TestClient,
) -> None:
    # Act
    respuesta = _subir(cliente, "vista-previa", _csv("TI,Tecnología,", "SOP,Soporte,XYZ"))
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json()["areas"] == [
        {"codigo": "TI", "nombre": "Tecnología", "superior": None},
        {"codigo": "SOP", "nombre": "Soporte", "superior": "XYZ"},
    ]
    assert [error["fila"] for error in respuesta.json()["errores"]] == [3]
    assert _areas_de_c(cliente) == []


def test_importar_areas_de_un_archivo_sin_filas_devuelve_422(cliente: TestClient) -> None:
    # Act
    respuesta = _subir(cliente, "archivo", _csv())
    # Assert
    mensaje = "El archivo no trae ninguna área"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_importar_areas_sin_catalogo_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _subir(
        cliente, "archivo", _csv("SOP,Soporte,"), usuario=RESPONSABLE, empresa=EMPRESA_D
    )
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
