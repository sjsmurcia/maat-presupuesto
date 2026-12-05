"""El tablero de cada área: lo ejecutado contra lo presupuestado por cuenta, en el mes, el período
y el acumulado (decisiones 7, 12, 19 a 21, 25, 28, 47, 99 a 101 y 105 a 110)."""

import uuid
from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    RESPONSABLE,
    cerrar_hasta,
    ejecutar_sql,
    encabezado_de,
    sembrar_un_responsable_en_c,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
VENTAS = uuid.UUID("00000000-0000-0000-0000-0000000000c4")
DIRECCION = uuid.UUID("00000000-0000-0000-0000-0000000000c5")
CENTROS = (("CC-1600", "ESPECIFICO", TI), ("CC-2100", "ESPECIFICO", VENTAS),
           ("CC-1920", "GENERICO", TI))  # CC-1920 no tiene regla: queda centralizado
EMPRESA = f"/api/empresas/{EMPRESA_C}"
# cuenta, área, centro, motivo, presupuesto y real de cada fila de la foto de enero y febrero
FOTO_DE_ENERO = (
    ("5204", TI, None, None, "100.00", "0.00"), ("5204", TI, "CC-1600", None, "0.00", "10.00"),
    ("5204", TI, "CC-1920", "SIN_REGLA", "0.00", "30.00"),
    ("4101", VENTAS, None, None, "1000.00", "0.00"),
    ("4101", VENTAS, "CC-2100", None, "0.00", "1200.00"),
)
FOTO_DE_FEBRERO = (
    ("5204", TI, None, None, "100.00", "0.00"), ("5204", TI, "CC-1600", None, "0.00", "95.00"),
    ("4101", VENTAS, None, None, "1000.00", "0.00"),
    ("4101", VENTAS, "CC-2100", None, "0.00", "800.00"),
)
# Lo real de marzo, el mes abierto: cuenta, centro, debe y haber.
REAL_DE_MARZO = (
    ("5204", "CC-1600", "250.00", "0.00"), ("5204", "CC-1920", "50.00", "0.00"),
    ("5204", "CC-2100", "25.00", "0.00"), ("4101", "CC-2100", "0.00", "900.00"),
)


def _crear(cliente: TestClient, ruta: str, cuerpo: dict[str, Any], metodo: str = "post") -> None:
    respuesta = cliente.request(
        metodo, f"{EMPRESA}/ejercicios/2027{ruta}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )
    assert respuesta.status_code in (200, 201), respuesta.json()


def _crear_linea(
    cliente: TestClient, cuenta: str, area: uuid.UUID, marzo: str, generico: str | None = None
) -> None:
    """Enero y febrero dicen 999.00: un mes cerrado sale de su foto, no de las líneas (21)."""
    montos = ["999.00", "999.00", marzo] + ["0.00"] * 9
    linea = {"cuenta": cuenta, "descripcion": f"Línea {cuenta}{generico or ''}",
             "area_id": str(area), "generico": generico, "montos": montos}
    _crear(cliente, "/lineas", linea)


def _subir_real(cliente: TestClient) -> None:
    filas = [f"P-{numero:03},2027-03-10,Movimiento,{cuenta},{centro},{debe},{haber}"
             for numero, (cuenta, centro, debe, haber) in enumerate(REAL_DE_MARZO, start=1)]
    contenido = "\n".join(["comprobante,fecha,descripcion,cuenta,centro_costo,debe,haber", *filas])
    respuesta = cliente.post(
        f"{EMPRESA}/ejercicios/2027/real", headers=encabezado_de(ANALISTA),
        files={"archivo": ("real-marzo.csv", contenido.encode(), "text/csv")},
    )
    assert respuesta.status_code == 201, respuesta.json()


def _sembrar_catalogo(motor: Engine) -> None:
    ejecutar_sql(
        motor,
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle) VALUES"
        " (:c, '4101', 'Ventas de contado', 'INGRESO', true),"
        " (:c, '5210', 'Viáticos', 'GASTO', true)",
        c=EMPRESA_C,
    )
    ejecutar_sql(motor, "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES"
                 " (:ti, :c, 'TI', 'TI'), (:ventas, :c, 'VEN', 'Ventas')",
                 ti=TI, ventas=VENTAS, c=EMPRESA_C)
    for codigo, tipo, area in CENTROS:
        ejecutar_sql(motor, "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id)"
                     " VALUES (:c, :codigo, :codigo, :tipo, :area)",
                     c=EMPRESA_C, codigo=codigo, tipo=tipo, area=area)
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio, ultimo_mes_cerrado)"
                 " VALUES (:c, 2027, 2)", c=EMPRESA_C)


def _guardar_cierre(motor: Engine, mes: int, foto: tuple[tuple[Any, ...], ...]) -> None:
    """Como dueño de la base: la foto que guardó el cierre de ese mes (decisión 21)."""
    ejecutar_sql(motor, "INSERT INTO cierres (empresa_id, ejercicio_id, mes, cerrado_por)"
                 " SELECT :c, id, :mes, :u FROM ejercicios WHERE empresa_id = :c",
                 c=EMPRESA_C, mes=mes, u=ANALISTA)
    for cuenta, area, centro, motivo, presupuesto, real in foto:
        destino = "DIRECTO" if motivo is None else "CENTRALIZADO"
        ejecutar_sql(
            motor,
            "INSERT INTO cierres_foto (empresa_id, cierre_id, cuenta, area_id, centro, origen,"
            " destino, motivo, presupuesto, real) VALUES (:c, (SELECT id FROM cierres WHERE"
            " empresa_id = :c AND mes = :mes), :cuenta, :area, :centro, :centro, :destino,"
            " :motivo, :presupuesto, :real)",
            c=EMPRESA_C, mes=mes, cuenta=cuenta, area=area, centro=centro, destino=destino,
            motivo=motivo, presupuesto=presupuesto, real=real,
        )


@pytest.fixture
def con_el_tablero(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Enero y febrero cerrados, marzo abierto con lo real cargado; el período va de 2 a 4."""
    _sembrar_catalogo(motor)
    _crear_linea(cliente, "5204", TI, "200.00")
    _crear_linea(cliente, "5204", TI, "40.00", generico="CC-1920")
    _crear_linea(cliente, "5210", TI, "60.00")
    _crear_linea(cliente, "4101", VENTAS, "1000.00")
    _crear(cliente, "/periodos", {"periodos": [[1, 1], [2, 4], [5, 12]]}, metodo="put")
    _subir_real(cliente)
    cerrar_hasta(motor, 2)  # lo aprueba
    _guardar_cierre(motor, 1, FOTO_DE_ENERO)
    _guardar_cierre(motor, 2, FOTO_DE_FEBRERO)
    yield cliente


def _ver_tablero(cliente: TestClient, mes: int = 3, usuario: uuid.UUID = ANALISTA) -> Response:
    return cliente.get(
        f"{EMPRESA}/ejercicios/2027/meses/{mes}/tablero", headers=encabezado_de(usuario)
    )


def _celda(
    presupuesto: str, real: str, variacion: str, porcentaje: str | None, lectura: str
) -> dict[str, Any]:
    return {"presupuesto": presupuesto, "real": real, "variacion": variacion,
            "porcentaje": porcentaje, "lectura": lectura}


def _area(tablero: dict[str, Any], area: uuid.UUID) -> dict[str, Any]:
    return next(fila for fila in tablero["areas"] if fila["area_id"] == str(area))


def _cuenta(area: dict[str, Any], codigo: str) -> dict[str, Any]:
    return next(fila for fila in area["cuentas"] if fila["cuenta"] == codigo)


def test_tablero_del_mes_abierto_dice_sus_meses_y_las_areas_con_algo(
    con_el_tablero: TestClient,
) -> None:
    # Act
    tablero = _ver_tablero(con_el_tablero).json()
    # Assert: el período 2 a 4 cuenta hasta marzo, y el acumulado va de enero a marzo (105)
    assert (tablero["mes"], tablero["cerrado"]) == (3, False)
    assert (tablero["periodo"], tablero["acumulado"]) == (
        {"mes_desde": 2, "mes_hasta": 3}, {"mes_desde": 1, "mes_hasta": 3},
    )
    assert [(area["codigo"], area["nombre"]) for area in tablero["areas"]] == [
        ("TI", "TI"), ("VEN", "Ventas"),
    ]


def test_tablero_suma_cada_cuenta_del_area_en_el_mes_el_periodo_y_el_acumulado(
    con_el_tablero: TestClient,
) -> None:
    # Act
    ti = _area(_ver_tablero(con_el_tablero).json(), TI)
    # Assert: enero y febrero salen de su foto (21), y marzo se calcula; real − presupuesto (106)
    assert [cuenta["cuenta"] for cuenta in ti["cuentas"]] == ["5204", "5210"]
    assert _cuenta(ti, "5204") == {
        "cuenta": "5204", "nombre": "Servicios en la nube", "naturaleza": "GASTO",
        "mes": _celda("240.00", "300.00", "60.00", "125.00", "SOBREGIRO"),
        "periodo": _celda("340.00", "395.00", "55.00", "116.18", "SOBREGIRO"),
        "acumulado": _celda("440.00", "435.00", "-5.00", "98.86", "DENTRO"),
    }
    assert _cuenta(ti, "5210")["mes"] == _celda("60.00", "0.00", "-60.00", "0.00", "SUBEJECUCION")


def test_tablero_lee_los_ingresos_con_sus_palabras_y_sin_presupuesto_sin_porcentaje(
    con_el_tablero: TestClient,
) -> None:
    # Act
    ventas = _area(_ver_tablero(con_el_tablero).json(), VENTAS)
    # Assert: el 90 % es la orilla de dentro (47 y 101); sin presupuesto, lo real manda (100)
    ingresos = _cuenta(ventas, "4101")
    assert [ingresos[columna] for columna in ("mes", "periodo", "acumulado")] == [
        _celda("1000.00", "900.00", "-100.00", "90.00", "DENTRO"),
        _celda("2000.00", "1700.00", "-300.00", "85.00", "MENOR_INGRESO"),
        _celda("3000.00", "2900.00", "-100.00", "96.67", "DENTRO"),
    ]
    assert _cuenta(ventas, "5204")["mes"] == _celda("0.00", "25.00", "25.00", None, "SOBREGIRO")


def test_tablero_da_un_total_por_naturaleza_sin_mezclar_ingresos_con_gastos(
    con_el_tablero: TestClient,
) -> None:
    # Act
    tablero = _ver_tablero(con_el_tablero).json()
    # Assert: el total tiene su propia lectura, que no es la de sus cuentas (107)
    assert _area(tablero, TI)["totales"] == [{
        "naturaleza": "GASTO",
        "mes": _celda("300.00", "300.00", "0.00", "100.00", "DENTRO"),
        "periodo": _celda("400.00", "395.00", "-5.00", "98.75", "DENTRO"),
        "acumulado": _celda("500.00", "435.00", "-65.00", "87.00", "SUBEJECUCION"),
    }]
    assert [total["naturaleza"] for total in _area(tablero, VENTAS)["totales"]] == [
        "INGRESO", "GASTO",
    ]


def test_tablero_de_un_mes_cerrado_sale_de_su_foto_guardada(con_el_tablero: TestClient) -> None:
    # Act
    tablero = _ver_tablero(con_el_tablero, mes=2).json()
    # Assert: las líneas dicen 999.00 en enero y febrero, pero la foto no cambia (21)
    ti = _area(tablero, TI)
    assert (tablero["cerrado"], tablero["periodo"]) == (True, {"mes_desde": 2, "mes_hasta": 2})
    assert [cuenta["cuenta"] for cuenta in ti["cuentas"]] == ["5204"]
    assert _cuenta(ti, "5204")["mes"] == _celda("100.00", "95.00", "-5.00", "95.00", "DENTRO")
    assert _cuenta(ti, "5204")["acumulado"] == _celda(
        "200.00", "135.00", "-65.00", "67.50", "SUBEJECUCION"
    )


def _aviso(mes: tuple[str, str], periodo: tuple[str, str], acumulado: tuple[str, str]) -> Any:
    """Lo que se quedó en CC-1920, que no tiene regla, en cada rango (decisión 110)."""
    columnas = {"mes": mes, "periodo": periodo, "acumulado": acumulado}
    return {
        "generico": "CC-1920", "cuenta": "5204", "motivo": "SIN_REGLA",
        **{columna: {"presupuesto": p, "real": r} for columna, (p, r) in columnas.items()},
    }


def test_tablero_avisa_en_el_area_del_generico_lo_que_quedo_ahi_con_su_motivo(
    con_el_tablero: TestClient,
) -> None:
    # Act
    tablero = _ver_tablero(con_el_tablero).json()
    # Assert: lo explica el dueño del genérico (12 y 20); lo de enero sigue en el acumulado (110)
    assert _area(tablero, TI)["avisos"] == [
        _aviso(("40.00", "50.00"), ("40.00", "50.00"), ("40.00", "80.00"))
    ]
    assert _area(tablero, VENTAS)["avisos"] == []


def test_tablero_trae_el_aviso_de_otro_mes_del_acumulado_en_cero_en_el_mes(
    con_el_tablero: TestClient,
) -> None:
    # Act: en febrero el genérico no tuvo nada; en enero se quedó con 30.00
    tablero = _ver_tablero(con_el_tablero, mes=2).json()
    # Assert (110)
    assert _area(tablero, TI)["avisos"] == [
        _aviso(("0.00", "0.00"), ("0.00", "0.00"), ("0.00", "30.00"))
    ]


def _armar_el_arbol(motor: Engine) -> None:
    """Dirección, sin nada propio, agrupa a TI, que agrupa a Ventas (decisión 25)."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:d, :c, 'DIR', 'Dirección')",
        d=DIRECCION, c=EMPRESA_C,
    )
    for area, superior in ((TI, DIRECCION), (VENTAS, TI)):
        ejecutar_sql(
            motor, "UPDATE areas SET area_superior_id = :s WHERE id = :a", a=area, s=superior
        )


def test_tablero_de_un_area_superior_suma_lo_propio_con_todo_lo_de_abajo(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange
    _armar_el_arbol(motor)
    # Act
    ti = _area(_ver_tablero(con_el_tablero).json(), TI)
    # Assert: lo propio no cambia, y el total con las sub-áreas lleva lo de Ventas (109)
    assert [total["naturaleza"] for total in ti["totales"]] == ["GASTO"]
    assert [(total["naturaleza"], total["mes"]) for total in ti["totales_con_sub_areas"]] == [
        ("INGRESO", _celda("1000.00", "900.00", "-100.00", "90.00", "DENTRO")),
        ("GASTO", _celda("300.00", "325.00", "25.00", "108.33", "SOBREGIRO")),
    ]


def test_tablero_muestra_el_area_superior_sin_nada_propio_y_la_sub_area_sin_total_de_abajo(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange
    _armar_el_arbol(motor)
    # Act
    tablero = _ver_tablero(con_el_tablero).json()
    # Assert: cada sub-área sale además como su propia área (109)
    direccion, ti, ventas = (_area(tablero, area) for area in (DIRECCION, TI, VENTAS))
    assert [area["codigo"] for area in tablero["areas"]] == ["DIR", "TI", "VEN"]
    assert (direccion["cuentas"], direccion["totales"]) == ([], [])
    assert direccion["totales_con_sub_areas"] == ti["totales_con_sub_areas"]
    assert ventas["totales_con_sub_areas"] is None


def test_tablero_lee_con_los_umbrales_de_la_empresa(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange: un 125 % ya no pasa del umbral superior (104)
    ejecutar_sql(motor, "UPDATE empresas SET umbral_superior = 130 WHERE id = :c", c=EMPRESA_C)
    # Act
    ti = _area(_ver_tablero(con_el_tablero).json(), TI)
    # Assert
    assert _cuenta(ti, "5204")["mes"]["lectura"] == "DENTRO"


@pytest.mark.parametrize("con_el_arbol", [False, True])
def test_tablero_muestra_solo_las_areas_del_usuario(
    con_el_tablero: TestClient, motor: Engine, con_el_arbol: bool
) -> None:
    # Arrange: el responsable tiene Administración y Nómina, sin nada, y ahora también Ventas;
    # con el árbol, no ve a TI ni a Dirección, que están arriba de Ventas (109)
    if con_el_arbol:
        _armar_el_arbol(motor)
    sembrar_un_responsable_en_c(motor)
    ejecutar_sql(
        motor,
        "INSERT INTO accesos_areas (acceso_id, empresa_id, area_id) SELECT id, :c, :ventas"
        " FROM accesos WHERE usuario_id = :r AND empresa_id = :c",
        c=EMPRESA_C, ventas=VENTAS, r=RESPONSABLE,
    )
    # Act
    tablero = _ver_tablero(con_el_tablero, usuario=RESPONSABLE).json()
    # Assert
    assert [area["area_id"] for area in tablero["areas"]] == [str(VENTAS)]


def test_tablero_de_un_mes_posterior_al_abierto_da_409(con_el_tablero: TestClient) -> None:
    # Act: un mes sin real todavía saldría en subejecución sin serlo (105)
    respuesta = _ver_tablero(con_el_tablero, mes=4)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {
        "mensaje": "El mes 4 todavía no está abierto: el mes abierto es el 3"
    }


def test_tablero_sin_el_presupuesto_aprobado_da_409(
    con_el_tablero: TestClient, motor: Engine
) -> None:
    # Arrange: la comparación vale contra el presupuesto aprobado (108)
    ejecutar_sql(
        motor,
        "UPDATE ejercicios SET estado = 'BORRADOR', aprobado_en = NULL WHERE empresa_id = :c",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _ver_tablero(con_el_tablero)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {
        "mensaje": "El presupuesto de 2027 no está aprobado: el tablero se ve desde que se aprueba"
    }


def test_tablero_de_una_empresa_sin_acceso_da_404(con_el_tablero: TestClient) -> None:
    # Act: el responsable solo tiene acceso a la empresa D
    respuesta = _ver_tablero(con_el_tablero, usuario=RESPONSABLE)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe la empresa {EMPRESA_C}"}
