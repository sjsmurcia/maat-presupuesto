"""La carga del archivo del real: la vista previa y la carga del mes abierto (37, 40 y 41)."""

import io
import uuid
from collections.abc import Iterator
from datetime import datetime

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from openpyxl import Workbook
from sqlalchemy import Engine, text

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
ENCABEZADO = "comprobante,fecha,descripcion,cuenta,centro_costo,debe,haber"
# El pago de la nube, con su contrapartida en bancos (decisión 62).
ASIENTO = (
    "P-001,2027-03-10,Pago de la nube,5204,CC-1600,1000.00,0.00",
    "P-001,2027-03-10,Pago de la nube,1101,,0.00,1000.00",
)


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Bancos, un centro de TI y el ejercicio 2027 con febrero cerrado: el mes abierto es marzo."""
    ejecutar_sql(
        motor,
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle) "
        "VALUES (:c, '1101', 'Bancos', 'ACTIVO', true)",
        c=EMPRESA_C,
    )
    ejecutar_sql(
        motor, "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:ti, :c, 'TI', 'TI')",
        ti=TI, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) "
        "VALUES (:c, 'CC-1600', 'Tecnología', 'ESPECIFICO', :ti)",
        c=EMPRESA_C, ti=TI,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO ejercicios (empresa_id, anio, ultimo_mes_cerrado) VALUES (:c, 2027, 2)",
        c=EMPRESA_C,
    )
    yield cliente


def _csv(*filas: str) -> bytes:
    return "\n".join([ENCABEZADO, *filas]).encode("utf-8")


def _subir(
    cliente: TestClient, ruta: str, contenido: bytes, nombre: str = "real-marzo.csv",
    usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/ejercicios/2027/real{ruta}",
        files={"archivo": (nombre, contenido, "application/octet-stream")},
        headers=encabezado_de(usuario),
    )


def _vista_previa(cliente: TestClient, contenido: bytes, **opciones: object) -> Response:
    return _subir(cliente, "/vista-previa", contenido, **opciones)


def _contar(motor: Engine, tabla: str) -> int:
    with motor.connect() as conexion:
        return conexion.scalar(text(f"SELECT count(*) FROM {tabla}"))


def test_vista_previa_de_un_asiento_toma_el_gasto_e_ignora_el_banco(
    con_catalogo: TestClient,
) -> None:
    # Act
    respuesta = _vista_previa(con_catalogo, _csv(*ASIENTO))
    # Assert: el archivo es del mes abierto, marzo
    assert respuesta.status_code == 200
    assert respuesta.json() == {
        "mes": 3, "movimientos": 1, "ignoradas": 1, "errores": [], "total": "1000.00",
    }


def test_vista_previa_junta_los_errores_del_archivo_y_los_del_dominio(
    con_catalogo: TestClient,
) -> None:
    # Arrange: la fila 2 tiene un monto que no se lee y la 3 es de abril (decisión 63)
    contenido = _csv(
        "P-001,2027-03-10,Luz,5204,CC-1600,diez,0.00",
        "P-002,2027-04-01,Luz,5204,CC-1600,10.00,0.00",
        "P-003,2027-03-11,Agua,5204,CC-1600,20.00,0.00",
    )
    # Act
    vista = _vista_previa(con_catalogo, contenido).json()
    # Assert: los errores van en el orden de las filas
    errores = vista["errores"]
    assert [error["fila"] for error in errores] == [2, 3]
    assert errores[0]["mensaje"] == "El debe «diez» no es un monto"
    assert "el archivo es del mes 3/2027" in errores[1]["mensaje"]
    assert (vista["movimientos"], vista["total"]) == (1, "20.00")


def test_vista_previa_no_guarda_nada(con_catalogo: TestClient, motor: Engine) -> None:
    # Act
    _vista_previa(con_catalogo, _csv(*ASIENTO))
    # Assert
    assert (_contar(motor, "cargas"), _contar(motor, "movimientos_reales")) == (0, 0)


def test_vista_previa_con_un_centro_inactivo_es_error_de_su_fila(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: un centro inactivo no recibe lo real (decisión 74)
    ejecutar_sql(motor, "UPDATE centros SET activo = false WHERE codigo = 'CC-1600'")
    # Act
    vista = _vista_previa(con_catalogo, _csv(*ASIENTO)).json()
    # Assert
    mensaje = "El centro CC-1600 no existe o está inactivo"
    assert vista["errores"] == [{"fila": 2, "mensaje": mensaje}]
    assert (vista["movimientos"], vista["total"]) == (0, "0.00")


@pytest.mark.parametrize(
    ("peso", "codigo"),
    # Con 4 MB justos se lee, y se rechaza por no ser CSV ni XLSX; con un byte más, ni se lee.
    [(4 * 1024 * 1024, 422), (4 * 1024 * 1024 + 1, 413)],
)
def test_vista_previa_rechaza_un_archivo_de_mas_de_4_mb_sin_leerlo(
    con_catalogo: TestClient, peso: int, codigo: int
) -> None:
    # Act: el límite es de la decisión 77
    respuesta = _vista_previa(con_catalogo, b"x" * peso, nombre="real.pdf")
    # Assert
    mensajes = {
        422: "El archivo tiene que ser CSV o XLSX",
        413: "El archivo pesa más de 4 MB, que es lo máximo que se puede subir",
    }
    assert (respuesta.status_code, respuesta.json()) == (codigo, {"mensaje": mensajes[codigo]})


def test_vista_previa_de_un_xlsx(con_catalogo: TestClient) -> None:
    # Arrange
    libro = Workbook()
    libro.active.append(ENCABEZADO.split(","))
    libro.active.append(["P-001", datetime(2027, 3, 10), "Pago", 5204, "CC-1600", 250.5, None])
    contenido = io.BytesIO()
    libro.save(contenido)
    # Act
    vista = _vista_previa(con_catalogo, contenido.getvalue(), nombre="real.xlsx").json()
    # Assert
    assert (vista["movimientos"], vista["errores"], vista["total"]) == (1, [], "250.50")


def test_vista_previa_sin_las_columnas_del_archivo_devuelve_422(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _vista_previa(con_catalogo, b"comprobante,fecha,cuenta\nP-001,2027-03-10,5204")
    # Assert
    mensaje = "Al archivo le faltan las columnas: descripcion, centro_costo, debe, haber"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_vista_previa_con_los_12_meses_cerrados_devuelve_409(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: un mes cerrado no acepta archivos (decisión 41)
    ejecutar_sql(
        motor,
        "UPDATE ejercicios SET ultimo_mes_cerrado = 12, estado = 'APROBADO', aprobado_en = now()",
    )
    # Act
    respuesta = _vista_previa(con_catalogo, _csv(*ASIENTO))
    # Assert
    mensaje = "El ejercicio 2027 tiene los 12 meses cerrados: ya no recibe archivos del real"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_vista_previa_sin_el_permiso_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable no carga lo real (decisión 52)
    respuesta = _vista_previa(cliente, _csv(*ASIENTO), usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso real.cargar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def test_vista_previa_de_un_ejercicio_que_no_existe_devuelve_404(cliente: TestClient) -> None:
    # Act
    respuesta = _vista_previa(cliente, _csv(*ASIENTO))
    # Assert
    mensaje = "No existe el ejercicio 2027"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})
