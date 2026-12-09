"""La ejecución por área de los reportes: el total, la serie, las mayores variaciones y las
cuentas de un área con sus sub-áreas, de enero al mes elegido (decisiones 105 a 109 y 136)."""

import uuid
from typing import Any

from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    RESPONSABLE,
    ROL_DE_C,
    SEGUNDO_ANALISTA,
    crear_rol_propio,
    ejecutar_sql,
    encabezado_de,
    sembrar_un_responsable_en_c,
)

# El mismo ejercicio del tablero: enero y febrero cerrados, y marzo abierto con lo real cargado.
from tests.api.test_rutas_del_tablero import (  # noqa: F401
    DIRECCION,
    TI,
    VENTAS,
    _armar_el_arbol,
    _celda,
    con_el_tablero,
)

EMPRESA = f"/api/empresas/{EMPRESA_C}"


def _ver(
    cliente: TestClient, mes: int = 3, area: uuid.UUID | None = None,
    usuario: uuid.UUID = ANALISTA,
) -> Response:
    parametros = {} if area is None else {"area_id": str(area)}
    return cliente.get(
        f"{EMPRESA}/ejercicios/2027/meses/{mes}/reportes/ejecucion-por-area",
        params=parametros, headers=encabezado_de(usuario),
    )


def _de(reporte: dict[str, Any], naturaleza: str) -> dict[str, Any]:
    return next(bloque for bloque in reporte["naturalezas"] if bloque["naturaleza"] == naturaleza)


def _serie(*meses: tuple[str, str]) -> list[dict[str, Any]]:
    return [
        {"mes": mes, "presupuesto": presupuesto, "real": real}
        for mes, (presupuesto, real) in enumerate(meses, start=1)
    ]


def test_reporte_sin_area_muestra_la_primera_con_algo_y_lista_las_que_ve(
    con_el_tablero: TestClient,
) -> None:
    # Act
    reporte = _ver(con_el_tablero).json()
    # Assert: por código, como el tablero
    assert (reporte["mes"], reporte["cerrado"], reporte["area_id"]) == (3, False, str(TI))
    assert [(area["codigo"], area["nombre"]) for area in reporte["areas"]] == [
        ("TI", "TI"), ("VEN", "Ventas"),
    ]
    assert [bloque["naturaleza"] for bloque in reporte["naturalezas"]] == ["GASTO"]


def test_reporte_da_el_total_del_mes_y_del_acumulado_como_el_tablero(
    con_el_tablero: TestClient,
) -> None:
    # Act
    gastos = _de(_ver(con_el_tablero).json(), "GASTO")
    # Assert: las mismas celdas que el total de TI en el tablero (107)
    assert gastos["total"] == {
        "mes": _celda("300.00", "300.00", "0.00", "100.00", "DENTRO"),
        "acumulado": _celda("500.00", "435.00", "-65.00", "87.00", "SUBEJECUCION"),
    }


def test_reporte_da_la_serie_de_enero_al_mes_elegido(con_el_tablero: TestClient) -> None:
    # Act
    gastos = _de(_ver(con_el_tablero).json(), "GASTO")
    # Assert: enero y febrero salen de su foto y marzo se calcula; abril no sale (105)
    assert gastos["serie"] == _serie(
        ("100.00", "40.00"), ("100.00", "95.00"), ("300.00", "300.00")
    )


def test_reporte_trae_cada_cuenta_con_su_mes_y_su_acumulado(con_el_tablero: TestClient) -> None:
    # Act
    gastos = _de(_ver(con_el_tablero).json(), "GASTO")
    # Assert
    assert gastos["cuentas"] == [
        {
            "cuenta": "5204", "nombre": "Servicios en la nube",
            "mes": _celda("240.00", "300.00", "60.00", "125.00", "SOBREGIRO"),
            "acumulado": _celda("440.00", "435.00", "-5.00", "98.86", "DENTRO"),
        },
        {
            "cuenta": "5210", "nombre": "Viáticos",
            "mes": _celda("60.00", "0.00", "-60.00", "0.00", "SUBEJECUCION"),
            "acumulado": _celda("60.00", "0.00", "-60.00", "0.00", "SUBEJECUCION"),
        },
    ]


def test_reporte_trae_las_mayores_variaciones_del_mes_y_no_las_del_acumulado(
    con_el_tablero: TestClient,
) -> None:
    # Act
    gastos = _de(_ver(con_el_tablero).json(), "GASTO")
    # Assert: en marzo las dos se apartaron L 60.00 y desempata el código; en el acumulado,
    # la 5210 (−60.00) iría antes que la 5204 (−5.00) (136)
    assert gastos["mayores_variaciones"] == [
        {
            "cuenta": "5204", "nombre": "Servicios en la nube",
            **_celda("240.00", "300.00", "60.00", "125.00", "SOBREGIRO"),
        },
        {
            "cuenta": "5210", "nombre": "Viáticos",
            **_celda("60.00", "0.00", "-60.00", "0.00", "SUBEJECUCION"),
        },
    ]


def test_reporte_trae_las_mayores_variaciones_de_cada_naturaleza_por_separado(
    con_el_tablero: TestClient,
) -> None:
    # Act
    reporte = _ver(con_el_tablero, area=VENTAS).json()
    # Assert: el ingreso no compite con el gasto (107)
    assert [
        [cuenta["cuenta"] for cuenta in bloque["mayores_variaciones"]]
        for bloque in reporte["naturalezas"]
    ] == [["4101"], ["5204"]]


def test_reporte_de_un_area_con_ingresos_y_gastos_trae_un_bloque_por_naturaleza(
    con_el_tablero: TestClient,
) -> None:
    # Act
    reporte = _ver(con_el_tablero, area=VENTAS).json()
    # Assert: ningún total mezcla ingresos con gastos (107); sin presupuesto, sin % (100)
    assert [bloque["naturaleza"] for bloque in reporte["naturalezas"]] == ["INGRESO", "GASTO"]
    assert _de(reporte, "INGRESO")["serie"] == _serie(
        ("1000.00", "1200.00"), ("1000.00", "800.00"), ("1000.00", "900.00")
    )
    assert _de(reporte, "GASTO")["total"]["mes"] == _celda(
        "0.00", "25.00", "25.00", None, "SOBREGIRO"
    )


def test_reporte_de_un_area_superior_suma_sus_sub_areas_en_la_misma_cuenta(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange: Dirección agrupa a TI, que agrupa a Ventas
    _armar_el_arbol(motor)
    # Act
    gastos = _de(_ver(con_el_tablero, area=TI).json(), "GASTO")
    # Assert: la 5204 de Ventas se suma a la de TI, como el total con sub-áreas (109)
    assert gastos["cuentas"][0]["mes"] == _celda("240.00", "325.00", "85.00", "135.42", "SOBREGIRO")
    assert gastos["total"]["mes"] == _celda("300.00", "325.00", "25.00", "108.33", "SOBREGIRO")


def test_reporte_con_el_arbol_muestra_primero_el_area_superior_sin_nada_propio(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange
    _armar_el_arbol(motor)
    # Act
    reporte = _ver(con_el_tablero).json()
    # Assert: Dirección no tiene nada propio, pero suma todo lo de abajo (109 y 113)
    assert reporte["area_id"] == str(DIRECCION)
    assert [area["codigo"] for area in reporte["areas"]] == ["DIR", "TI", "VEN"]
    assert _de(reporte, "GASTO")["total"]["mes"]["real"] == "325.00"


def test_reporte_de_un_mes_cerrado_sale_de_su_foto(con_el_tablero: TestClient) -> None:
    # Act
    reporte = _ver(con_el_tablero, mes=2).json()
    # Assert: las líneas dicen 999.00 en febrero, pero la foto no cambia (21)
    gastos = _de(reporte, "GASTO")
    assert reporte["cerrado"] is True
    assert gastos["total"]["mes"] == _celda("100.00", "95.00", "-5.00", "95.00", "DENTRO")
    assert gastos["serie"] == _serie(("100.00", "40.00"), ("100.00", "95.00"))


def test_reporte_del_responsable_trae_solo_sus_areas(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange: Administración y Nómina no tienen nada; Ventas sí (52)
    sembrar_un_responsable_en_c(motor)
    ejecutar_sql(
        motor,
        "INSERT INTO accesos_areas (acceso_id, empresa_id, area_id) SELECT id, :c, :ventas"
        " FROM accesos WHERE usuario_id = :r AND empresa_id = :c",
        c=EMPRESA_C, ventas=VENTAS, r=RESPONSABLE,
    )
    # Act
    reporte = _ver(con_el_tablero, usuario=RESPONSABLE).json()
    # Assert
    assert [area["area_id"] for area in reporte["areas"]] == [str(VENTAS)]
    assert reporte["area_id"] == str(VENTAS)


def test_reporte_sin_nada_que_comparar_no_trae_areas_ni_naturalezas(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable tiene Administración y Nómina, sin nada
    sembrar_un_responsable_en_c(motor)
    # Act
    reporte = _ver(con_el_tablero, usuario=RESPONSABLE).json()
    # Assert
    assert (reporte["areas"], reporte["area_id"], reporte["naturalezas"]) == ([], None, [])


def test_reporte_de_un_area_que_no_ve_da_404(con_el_tablero: TestClient, motor: Engine) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    # Act: no revela que el área existe (51)
    respuesta = _ver(con_el_tablero, area=TI, usuario=RESPONSABLE)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el área {TI}"}


def test_reporte_sin_reportes_ver_da_403(con_el_tablero: TestClient, motor: Engine) -> None:
    # Arrange: un rol propio que ve el tablero pero no los reportes
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    ejecutar_sql(
        motor, "UPDATE accesos SET rol_id = :r WHERE usuario_id = :s",
        r=ROL_DE_C, s=SEGUNDO_ANALISTA,
    )
    # Act
    respuesta = _ver(con_el_tablero, usuario=SEGUNDO_ANALISTA)
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso reportes.ver en esta empresa"}


def test_reporte_de_un_mes_posterior_al_abierto_da_409(con_el_tablero: TestClient) -> None:
    # Act
    respuesta = _ver(con_el_tablero, mes=4)
    # Assert: un mes sin real saldría en subejecución sin serlo (105)
    assert respuesta.status_code == 409
    assert respuesta.json() == {
        "mensaje": "El mes 4 todavía no está abierto: el mes abierto es el 3"
    }


def test_reporte_sin_el_presupuesto_aprobado_da_409(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(
        motor,
        "UPDATE ejercicios SET estado = 'BORRADOR', aprobado_en = NULL WHERE empresa_id = :c",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _ver(con_el_tablero)
    # Assert (108)
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": (
        "El presupuesto de 2027 no está aprobado: los reportes se ven desde que se aprueba"
    )}


def test_reporte_de_una_empresa_sin_acceso_da_404(con_el_tablero: TestClient) -> None:
    # Act: el responsable solo tiene acceso a la empresa D
    respuesta = _ver(con_el_tablero, usuario=RESPONSABLE)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe la empresa {EMPRESA_C}"}
