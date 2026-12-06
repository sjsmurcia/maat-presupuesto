"""Las cuentas por archivo: plantilla, vista previa y todo o nada (decisiones 39, 40, 119 y 122)."""

import io
import uuid

from fastapi.testclient import TestClient
from httpx import Response
from openpyxl import load_workbook

from tests.api.datos_de_prueba import ANALISTA, EMPRESA_C, EMPRESA_D, RESPONSABLE, encabezado_de

SEMBRADAS = ["5", "5204", "5299"]  # las cuentas de la empresa C en conftest


def _csv(*filas: str) -> bytes:
    return "\n".join(["codigo,nombre,superior,naturaleza,detalle", *filas]).encode("utf-8")


def _subir(
    cliente: TestClient, ruta: str, contenido: bytes, usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/cuentas/{ruta}",
        files={"archivo": ("cuentas.csv", contenido, "text/csv")}, headers=encabezado_de(usuario),
    )


def _cuentas_de_c(cliente: TestClient) -> list[str]:
    respuesta = cliente.get(f"/api/empresas/{EMPRESA_C}/cuentas", headers=encabezado_de(ANALISTA))
    return [cuenta["codigo"] for cuenta in respuesta.json()]


def test_descargar_la_plantilla_de_cuentas_trae_solo_el_encabezado(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_C}/cuentas/plantilla", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.status_code == 200
    hoja = load_workbook(io.BytesIO(respuesta.content)).active
    assert list(hoja.iter_rows(values_only=True)) == [
        ("codigo", "nombre", "superior", "naturaleza", "detalle")
    ]


def test_importar_cuentas_guarda_cada_una_activa_bajo_su_grupo(cliente: TestClient) -> None:
    # Act: la 4101 viene antes que su grupo, y la 5205 cuelga de la 5 que ya existe
    respuesta = _subir(cliente, "archivo", _csv(
        "4101,Ventas,4,INGRESO,sí", "4,Ingresos,,INGRESO,no", "5205,Antivirus,5,GASTO,Sí",
    ))
    # Assert
    assert respuesta.status_code == 201
    assert [
        (c["codigo"], c["codigo_superior"], c["naturaleza"], c["es_detalle"], c["activa"])
        for c in respuesta.json()
    ] == [
        ("4", None, "INGRESO", False, True), ("4101", "4", "INGRESO", True, True),
        ("5205", "5", "GASTO", True, True),
    ]
    assert _cuentas_de_c(cliente) == ["4", "4101", "5", "5204", "5205", "5299"]


def test_importar_cuentas_con_un_error_no_guarda_ninguna(cliente: TestClient) -> None:
    # Act: los errores del dominio y los de las celdas salen juntos, en el orden de las filas
    respuesta = _subir(cliente, "archivo", _csv(
        "520401,Almacenamiento,5204,GASTO,sí", "1101,Caja,5,ACTIVO,sí",
        "5206,Agua,5,GASTO,tal vez", "5204,Nube,5,GASTO,sí",
    ))
    # Assert
    assert respuesta.status_code == 422
    errores = respuesta.json()["errores"]
    assert [error["fila"] for error in errores] == [2, 3, 4, 5]
    assert "superior 5204 es de detalle" in errores[0]["mensaje"]
    assert "superior 5 es de GASTO, no de ACTIVO" in errores[1]["mensaje"]
    assert errores[2]["mensaje"] == "El detalle se escribe «sí» o «no», no «tal vez»"
    assert "5204 ya existe" in errores[3]["mensaje"]
    assert _cuentas_de_c(cliente) == SEMBRADAS


def test_ver_vista_previa_de_cuentas_muestra_las_filas_y_los_errores_sin_guardar(
    cliente: TestClient,
) -> None:
    # Act
    contenido = _csv("5205,Antivirus,5,GASTO,sí", "6,Otros,,OTRA,no")
    respuesta = _subir(cliente, "vista-previa", contenido)
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json()["cuentas"] == [
        {"codigo": "5205", "nombre": "Antivirus", "superior": "5", "naturaleza": "GASTO",
         "es_detalle": True},
        {"codigo": "6", "nombre": "Otros", "superior": None, "naturaleza": "OTRA",
         "es_detalle": False},
    ]
    assert [error["fila"] for error in respuesta.json()["errores"]] == [3]
    assert _cuentas_de_c(cliente) == SEMBRADAS


def test_importar_cuentas_de_un_archivo_sin_filas_devuelve_422(cliente: TestClient) -> None:
    # Act
    respuesta = _subir(cliente, "archivo", _csv())
    # Assert
    mensaje = "El archivo no trae ninguna cuenta"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_importar_cuentas_sin_catalogo_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable de D solo ve el presupuesto y el tablero (decisión 52)
    respuesta = _subir(
        cliente, "archivo", _csv("5205,Antivirus,,GASTO,sí"), usuario=RESPONSABLE,
        empresa=EMPRESA_D,
    )
    # Assert
    mensaje = "Te falta el permiso catalogo.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
