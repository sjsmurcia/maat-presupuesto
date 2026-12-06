"""La pantalla del presupuesto en una respuesta: líneas, subtotales, totales y el año anterior."""

import uuid
from typing import Any

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    AREA_D,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
VENTAS = uuid.UUID("00000000-0000-0000-0000-0000000000c2")
VENTAS_D = uuid.UUID("00000000-0000-0000-0000-0000000000d2")
NUBE = uuid.UUID("00000000-0000-0000-0000-0000000000e1")  # 5204, TI, gasto compartido
CORREO = uuid.UUID("00000000-0000-0000-0000-0000000000e2")  # 5204, Ventas
ANTIVIRUS = uuid.UUID("00000000-0000-0000-0000-0000000000e3")  # 5205, Ventas
IDS = {"c": EMPRESA_C, "ti": TI, "vta": VENTAS, "nube": NUBE, "correo": CORREO, "anti": ANTIVIRUS}


def _dinero(*valores: int) -> list[str]:
    return [f"{valor}.00" for valor in valores]


def _sembrar_catalogo_de_c(motor: Engine) -> None:
    ejecutar_sql(
        motor,
        "INSERT INTO cuentas (empresa_id, codigo, nombre, codigo_superior, naturaleza, es_detalle)"
        " VALUES (:c, '5205', 'Licencias de software', '5', 'GASTO', true)",
        **IDS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre) "
        "VALUES (:ti, :c, 'TI', 'Tecnología'), (:vta, :c, 'VTA', 'Ventas')",
        **IDS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) "
        "VALUES (:c, 'CC-1920', 'Nube compartida', 'GENERICO', :ti)",
        **IDS,
    )


def _sembrar_2026_aprobado(motor: Engine) -> None:
    """El año anterior aprobado: Nube de TI a 100 al mes y Antivirus de TI a 10."""
    ejecutar_sql(
        motor,
        "INSERT INTO ejercicios (empresa_id, anio, estado, aprobado_en) "
        "VALUES (:c, 2026, 'APROBADO', now())",
        **IDS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id) "
        "SELECT :c, id, cuenta, descripcion, :ti FROM ejercicios, "
        "(VALUES ('5204', 'Nube'), ('5205', 'Antivirus')) AS l(cuenta, descripcion) "
        "WHERE empresa_id = :c AND anio = 2026",
        **IDS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO montos (linea_id, mes, empresa_id, monto) "
        "SELECT l.id, mes, :c, CASE l.cuenta WHEN '5204' THEN 100 ELSE 10 END "
        "FROM lineas l JOIN ejercicios e ON e.id = l.ejercicio_id, generate_series(1, 12) AS mes "
        "WHERE e.empresa_id = :c AND e.anio = 2026",
        **IDS,
    )


def _sembrar_2027(motor: Engine) -> None:
    """El borrador: Nube (10 × mes), Correo (50) y Antivirus (20), en dos semestres."""
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2027)", **IDS)
    ejecutar_sql(
        motor,
        "INSERT INTO lineas (id, empresa_id, ejercicio_id, cuenta, descripcion, area_id, generico) "
        "SELECT l.id, :c, e.id, l.cuenta, l.descripcion, l.area, l.generico FROM ejercicios e, "
        "(VALUES (CAST(:nube AS uuid), '5204', 'Nube', CAST(:ti AS uuid), 'CC-1920'), "
        "(CAST(:correo AS uuid), '5204', 'Correo', CAST(:vta AS uuid), NULL), "
        "(CAST(:anti AS uuid), '5205', 'Antivirus', CAST(:vta AS uuid), NULL)) "
        "AS l(id, cuenta, descripcion, area, generico) WHERE e.empresa_id = :c AND e.anio = 2027",
        **IDS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO montos (linea_id, mes, empresa_id, monto) "
        "SELECT l.id, mes, :c, CASE l.id WHEN :nube THEN 10 * mes WHEN :correo THEN 50 ELSE 20 END "
        "FROM lineas l, generate_series(1, 12) AS mes WHERE l.id IN (:nube, :correo, :anti)",
        **IDS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO periodos (empresa_id, ejercicio_id, mes_desde, mes_hasta) "
        "SELECT :c, id, desde, hasta FROM ejercicios, (VALUES (1, 6), (7, 12)) AS p(desde, hasta) "
        "WHERE empresa_id = :c AND anio = 2027",
        **IDS,
    )


@pytest.fixture
def con_presupuestos(cliente: TestClient, motor: Engine) -> TestClient:
    _sembrar_catalogo_de_c(motor)
    _sembrar_2026_aprobado(motor)
    _sembrar_2027(motor)
    return cliente


def _ver(
    cliente: TestClient, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C,
    anio: int = 2027,
) -> dict[str, Any]:
    ruta = f"/api/empresas/{empresa}/ejercicios/{anio}/presupuesto"
    return cliente.get(ruta, headers=encabezado_de(usuario)).json()


def test_ver_presupuesto_trae_el_ejercicio_y_sus_periodos(con_presupuestos: TestClient) -> None:
    # Act
    vista = _ver(con_presupuestos)
    # Assert
    assert vista["ejercicio"] == {"anio": 2027, "estado": "BORRADOR", "ultimo_mes_cerrado": 0}
    semestres = [{"mes_desde": 1, "mes_hasta": 6}, {"mes_desde": 7, "mes_hasta": 12}]
    assert vista["periodos"] == semestres


def test_ver_presupuesto_cada_linea_trae_sus_periodos_y_el_anio_anterior(
    con_presupuestos: TestClient,
) -> None:
    # Act
    lineas = _ver(con_presupuestos)["lineas"]
    # Assert: Nube ya existía en 2026 con la misma cuenta, descripción y área (decisión 36)
    assert [linea["descripcion"] for linea in lineas] == ["Correo", "Nube", "Antivirus"]
    assert lineas[1] == {
        "id": str(NUBE), "cuenta": "5204", "descripcion": "Nube", "area_id": str(TI),
        "generico": "CC-1920", "montos": _dinero(*range(10, 130, 10)), "total": "780.00",
        "por_periodo": _dinero(210, 570), "anterior": "1200.00", "ajustes": [],
        "vigente": {
            "montos": _dinero(*range(10, 130, 10)), "por_periodo": _dinero(210, 570),
            "total": "780.00",
        },
    }


def test_ver_presupuesto_una_linea_que_no_existia_trae_el_anterior_en_null(
    con_presupuestos: TestClient,
) -> None:
    # Act: Correo es nueva y Antivirus en 2026 era de TI, no de Ventas
    lineas = _ver(con_presupuestos)["lineas"]
    # Assert
    assert [(linea["descripcion"], linea["anterior"]) for linea in lineas] == [
        ("Correo", None), ("Nube", "1200.00"), ("Antivirus", None),
    ]


def test_ver_presupuesto_suma_por_cuenta_con_su_anio_anterior(con_presupuestos: TestClient) -> None:
    # Act
    cuentas = _ver(con_presupuestos)["cuentas"]
    # Assert: por cuenta el anterior va siempre (decisión 36)
    assert cuentas == [
        {"cuenta": "5204", "montos": _dinero(*range(60, 180, 10)),
         "por_periodo": _dinero(510, 870), "total": "1380.00", "anterior": "1200.00"},
        {"cuenta": "5205", "montos": _dinero(*[20] * 12),
         "por_periodo": _dinero(120, 120), "total": "240.00", "anterior": "120.00"},
    ]


def test_ver_presupuesto_suma_el_total_del_ejercicio_y_sus_cifras(
    con_presupuestos: TestClient,
) -> None:
    # Act
    vista = _ver(con_presupuestos)
    # Assert: lo compartido es lo de las líneas con genérico (decisión 29)
    assert vista["total"] == {
        "montos": _dinero(*range(80, 200, 10)),
        "por_periodo": _dinero(630, 990),
        "total": "1620.00",
    }
    assert vista["cifras"] == {
        "total": "1620.00", "compartido": "780.00", "lineas": 3, "cuentas": 2, "responsables": 2,
    }


def test_ver_presupuesto_con_el_anio_anterior_sin_aprobar_trae_el_anterior_en_null(
    con_presupuestos: TestClient, motor: Engine
) -> None:
    # Arrange: solo cuenta el aprobado del año anterior (decisión 36)
    ejecutar_sql(
        motor, "UPDATE ejercicios SET estado = 'BORRADOR', aprobado_en = NULL WHERE anio = 2026"
    )
    # Act
    vista = _ver(con_presupuestos)
    # Assert
    assert {linea["anterior"] for linea in vista["lineas"]} == {None}
    assert {cuenta["anterior"] for cuenta in vista["cuentas"]} == {None}


def test_ver_presupuesto_una_cuenta_sin_lineas_en_el_anio_anterior_trae_cero(
    con_presupuestos: TestClient, motor: Engine
) -> None:
    # Arrange: en 2026 no hubo Antivirus, pero el año sí está aprobado
    ejecutar_sql(
        motor,
        "DELETE FROM montos WHERE linea_id IN (SELECT l.id FROM lineas l JOIN ejercicios e "
        "ON e.id = l.ejercicio_id WHERE e.anio = 2026 AND l.cuenta = '5205')",
    )
    ejecutar_sql(
        motor,
        "DELETE FROM lineas WHERE cuenta = '5205' AND ejercicio_id IN "
        "(SELECT id FROM ejercicios WHERE anio = 2026)",
    )
    # Act
    cuentas = _ver(con_presupuestos)["cuentas"]
    # Assert
    assert [(cuenta["cuenta"], cuenta["anterior"]) for cuenta in cuentas] == [
        ("5204", "1200.00"), ("5205", "0.00"),
    ]


def test_ver_presupuesto_una_cuenta_sin_lineas_este_anio_sale_en_cero_con_su_anterior(
    con_presupuestos: TestClient, motor: Engine
) -> None:
    # Arrange: en 2027 nadie presupuestó Antivirus, que en 2026 sumó 120
    ejecutar_sql(motor, "DELETE FROM montos WHERE linea_id = :anti", anti=ANTIVIRUS)
    ejecutar_sql(motor, "DELETE FROM lineas WHERE id = :anti", anti=ANTIVIRUS)
    # Act
    cuentas = _ver(con_presupuestos)["cuentas"]
    # Assert: la cuenta sale igual, para que se note que falta (decisión 36)
    assert cuentas[1] == {
        "cuenta": "5205", "montos": _dinero(*[0] * 12),
        "por_periodo": _dinero(0, 0), "total": "0.00", "anterior": "120.00",
    }


def test_ver_presupuesto_sin_periodos_trae_por_periodo_vacio(
    con_presupuestos: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(motor, "DELETE FROM periodos WHERE empresa_id = :c", c=EMPRESA_C)
    # Act
    vista = _ver(con_presupuestos)
    # Assert
    assert (vista["periodos"], vista["total"]["por_periodo"]) == ([], [])
    assert {tuple(linea["por_periodo"]) for linea in vista["lineas"]} == {()}


def test_ver_presupuesto_del_responsable_solo_suma_sus_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: en D, el responsable es de TI; Ventas no la ve (decisión 52)
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:vta, :d, 'VTA', 'Ventas')",
        vta=VENTAS_D, d=EMPRESA_D,
    )
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:d, 2027)", d=EMPRESA_D)
    ejecutar_sql(
        motor,
        "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id) "
        "SELECT :d, id, '4101', l.descripcion, l.area FROM ejercicios, "
        "(VALUES ('Ventas TI', CAST(:ti AS uuid)), ('Ventas de Ventas', CAST(:vta AS uuid))) "
        "AS l(descripcion, area) WHERE empresa_id = :d",
        d=EMPRESA_D, ti=AREA_D, vta=VENTAS_D,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO montos (linea_id, mes, empresa_id, monto) "
        "SELECT id, mes, empresa_id, CASE area_id WHEN :ti THEN 10 ELSE 50 END "
        "FROM lineas, generate_series(1, 12) AS mes WHERE empresa_id = :d",
        d=EMPRESA_D, ti=AREA_D,
    )
    # Act
    vista = _ver(cliente, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    assert [linea["descripcion"] for linea in vista["lineas"]] == ["Ventas TI"]
    assert vista["cifras"] == {
        "total": "120.00", "compartido": "0.00", "lineas": 1, "cuentas": 1, "responsables": 1,
    }
    assert [(cuenta["total"], cuenta["anterior"]) for cuenta in vista["cuentas"]] == [
        ("120.00", None)
    ]


def test_ver_presupuesto_de_un_ejercicio_que_no_existe_devuelve_404(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_C}/ejercicios/2030/presupuesto", headers=encabezado_de(ANALISTA)
    )
    # Assert
    mensaje = "No existe el ejercicio 2030"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})
