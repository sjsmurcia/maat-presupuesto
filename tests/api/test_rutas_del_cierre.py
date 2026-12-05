"""La foto del cierre de un mes, y cerrarlo: lo presupuestado y lo real repartidos con las
reglas de ese mes (decisiones 12, 21, 45, 46, 82, 95 a 97, 99, 102 y 103)."""

import uuid
from collections.abc import Iterator
from decimal import Decimal
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    RESPONSABLE,
    cerrar_hasta,
    encabezado_de,
    ejecutar_sql,
    sembrar_un_responsable_en_c,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
VENTAS = uuid.UUID("00000000-0000-0000-0000-0000000000c4")
CENTROS = (
    ("CC-1600", "ESPECIFICO", TI),
    ("CC-1700", "INSTITUCIONAL", TI),
    ("CC-2100", "ESPECIFICO", VENTAS),
    ("CC-2200", "ESPECIFICO", VENTAS),  # no está en la base de metros
    ("CC-1900", "GENERICO", TI),  # la nube: dos pedazos enteros
    ("CC-1910", "GENERICO", TI),  # el alquiler: por los metros, toda la base y unos destinos
    ("CC-1920", "GENERICO", TI),  # sin regla
    ("CC-1930", "GENERICO", TI),  # un fijo de 500 que lo real no alcanza
    ("CC-1940", "GENERICO", TI),  # por una base que no tiene valores en marzo
)
# Lo real de marzo, el mes abierto: un movimiento por centro.
REAL_DE_MARZO = (
    ("CC-1600", "1000.00"), ("CC-1700", "70.00"), ("CC-1900", "300.00"), ("CC-1910", "100.00"),
    ("CC-1920", "50.00"), ("CC-1930", "200.00"), ("CC-1940", "80.00"),
)
EMPRESA = f"/api/empresas/{EMPRESA_C}"


def _crear(cliente: TestClient, ruta: str, cuerpo: dict[str, Any]) -> dict[str, Any]:
    respuesta = cliente.post(f"{EMPRESA}{ruta}", json=cuerpo, headers=encabezado_de(ANALISTA))
    assert respuesta.status_code == 201, respuesta.json()
    return respuesta.json()


def _crear_base(cliente: TestClient, nombre: str, mes_desde: int, valores: dict[str, str]) -> str:
    base_id = _crear(cliente, "/bases", {"nombre": nombre})["id"]
    vigencia = {
        "mes_desde": mes_desde,
        "valores": [{"destino": centro, "valor": valor} for centro, valor in valores.items()],
    }
    _crear(cliente, f"/ejercicios/2027/bases/{base_id}/vigencias", vigencia)
    return base_id


def _crear_regla(
    cliente: TestClient, generico: str, pedazos: list[dict[str, Any]],
    fijos: tuple[dict[str, str], ...] = (),
) -> None:
    regla = {
        "generico": generico, "cuenta": "5204", "mes_desde": 3, "pedazos": pedazos,
        "fijos": list(fijos),
    }
    _crear(cliente, "/ejercicios/2027/reglas", regla)


def _crear_linea(
    cliente: TestClient, descripcion: str, marzo: str, generico: str | None = None
) -> None:
    montos = ["0.00", "0.00", marzo] + ["0.00"] * 9
    linea = {
        "cuenta": "5204", "descripcion": descripcion, "area_id": str(TI),
        "generico": generico, "montos": montos,
    }
    _crear(cliente, "/ejercicios/2027/lineas", linea)


def _debe_y_haber(monto: str) -> str:
    """Un monto negativo es un reverso: va en el haber."""
    return f"0.00,{monto[1:]}" if monto.startswith("-") else f"{monto},0.00"


def _mandar_real(cliente: TestClient, movimientos: tuple[tuple[str, str], ...]) -> Response:
    filas = [
        f"P-{numero:03},2027-03-10,Gasto,5204,{centro},{_debe_y_haber(monto)}"
        for numero, (centro, monto) in enumerate(movimientos, start=1)
    ]
    contenido = "\n".join(["comprobante,fecha,descripcion,cuenta,centro_costo,debe,haber", *filas])
    return cliente.post(
        f"{EMPRESA}/ejercicios/2027/real", headers=encabezado_de(ANALISTA),
        files={"archivo": ("real-marzo.csv", contenido.encode(), "text/csv")},
    )


def _subir_real(cliente: TestClient, movimientos: tuple[tuple[str, str], ...]) -> None:
    respuesta = _mandar_real(cliente, movimientos)
    assert respuesta.status_code == 201, respuesta.json()


def _sembrar_catalogo(motor: Engine) -> None:
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES"
        " (:ti, :c, 'TI', 'TI'), (:ventas, :c, 'VEN', 'Ventas')",
        ti=TI, ventas=VENTAS, c=EMPRESA_C,
    )
    for codigo, tipo, area in CENTROS:
        ejecutar_sql(
            motor,
            "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id)"
            " VALUES (:c, :codigo, :codigo, :tipo, :area)",
            c=EMPRESA_C, codigo=codigo, tipo=tipo, area=area,
        )
    # febrero ya se cerró: el mes abierto es marzo (decisión 46)
    ejecutar_sql(
        motor,
        "INSERT INTO ejercicios (empresa_id, anio, ultimo_mes_cerrado) VALUES (:c, 2027, 2)",
        c=EMPRESA_C,
    )


@pytest.fixture
def con_el_mes(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Marzo abierto, con una regla de cada clase, tres líneas y lo real cargado."""
    _sembrar_catalogo(motor)
    metros = _crear_base(cliente, "Metros", 3, {"CC-1600": "30", "CC-1700": "20", "CC-2100": "50"})
    empleados = _crear_base(cliente, "Empleados", 4, {"CC-1600": "1"})
    _crear_regla(
        cliente, "CC-1900",
        [{"porcentaje": "60", "centro": "CC-1600"}, {"porcentaje": "40", "centro": "CC-2100"}],
    )
    _crear_regla(
        cliente, "CC-1910",
        [
            {"porcentaje": "50", "base_id": metros, "toda_la_base": True},
            # CC-2200 no tiene valor en la base: no recibe (decisión 102)
            {"porcentaje": "50", "base_id": metros, "destinos": ["CC-1600", "CC-2100", "CC-2200"]},
        ],
    )
    _crear_regla(
        cliente, "CC-1930", [{"porcentaje": "100", "centro": "CC-2100"}],
        fijos=({"centro": "CC-1600", "monto": "500.00"},),
    )
    _crear_regla(
        cliente, "CC-1940", [{"porcentaje": "100", "base_id": empleados, "toda_la_base": True}]
    )
    _crear_linea(cliente, "Servidores", "900.00")
    _crear_linea(cliente, "Nube compartida", "250.00", generico="CC-1900")
    _crear_linea(cliente, "Licencias", "40.00", generico="CC-1920")
    _subir_real(cliente, REAL_DE_MARZO)
    yield cliente


def _ver_cierre(cliente: TestClient, mes: int = 3, usuario: uuid.UUID = ANALISTA) -> Response:
    return cliente.get(
        f"{EMPRESA}/ejercicios/2027/meses/{mes}/cierre", headers=encabezado_de(usuario)
    )


def _fila(
    area: uuid.UUID, centro: str | None, origen: str | None, destino: str,
    presupuesto: str, real: str, motivo: str | None = None,
) -> dict[str, Any]:
    return {
        "cuenta": "5204", "area_id": str(area), "centro": centro, "origen": origen,
        "destino": destino, "motivo": motivo, "presupuesto": presupuesto, "real": real,
    }


def _contar(motor: Engine, tabla: str) -> int:
    with motor.connect() as conexion:
        return conexion.scalar(text(f"SELECT count(*) FROM {tabla}"))


def _ultimo_cerrado(motor: Engine) -> int:
    with motor.connect() as conexion:
        return conexion.scalar(text("SELECT ultimo_mes_cerrado FROM ejercicios"))


def test_ver_cierre_del_mes_abierto_reparte_presupuesto_y_real_con_la_regla_del_mes(
    con_el_mes: TestClient,
) -> None:
    # Act
    respuesta = _ver_cierre(con_el_mes)
    # Assert: el presupuesto sin genérico es del área, sin centro (decisión 97)
    assert respuesta.status_code == 200
    assert (respuesta.json()["mes"], respuesta.json()["cerrado"]) == (3, False)
    assert respuesta.json()["filas"] == [
        _fila(TI, None, None, "DIRECTO", "900.00", "0.00"),
        _fila(TI, "CC-1600", "CC-1600", "DIRECTO", "0.00", "1000.00"),
        _fila(TI, "CC-1600", "CC-1900", "DISTRIBUIDO", "150.00", "180.00"),
        _fila(TI, "CC-1600", "CC-1910", "DISTRIBUIDO", "0.00", "33.75"),
        _fila(TI, "CC-1700", "CC-1700", "CENTRALIZADO", "0.00", "70.00"),
        _fila(TI, "CC-1700", "CC-1910", "DISTRIBUIDO", "0.00", "10.00"),
        _fila(TI, "CC-1920", "CC-1920", "CENTRALIZADO", "40.00", "50.00", "SIN_REGLA"),
        _fila(
            TI, "CC-1930", "CC-1930", "CENTRALIZADO", "0.00", "200.00",
            "NO_ALCANZA_PARA_LOS_FIJOS",
        ),
        _fila(TI, "CC-1940", "CC-1940", "CENTRALIZADO", "0.00", "80.00", "BASE_SIN_VALORES"),
        _fila(VENTAS, "CC-2100", "CC-1900", "DISTRIBUIDO", "100.00", "120.00"),
        _fila(VENTAS, "CC-2100", "CC-1910", "DISTRIBUIDO", "0.00", "56.25"),
    ]


def test_ver_cierre_avisa_lo_que_quedo_en_el_generico_con_su_motivo(
    con_el_mes: TestClient,
) -> None:
    # Act
    cierre = _ver_cierre(con_el_mes).json()
    # Assert: el institucional queda centralizado sin aviso (decisión 12)
    assert cierre["avisos"] == [
        {
            "generico": "CC-1920", "cuenta": "5204", "motivo": "SIN_REGLA",
            "presupuesto": "40.00", "real": "50.00",
        },
        {
            "generico": "CC-1930", "cuenta": "5204", "motivo": "NO_ALCANZA_PARA_LOS_FIJOS",
            "presupuesto": "0.00", "real": "200.00",
        },
        {
            "generico": "CC-1940", "cuenta": "5204", "motivo": "BASE_SIN_VALORES",
            "presupuesto": "0.00", "real": "80.00",
        },
    ]
    assert cierre["totales"] == {"presupuesto": "1190.00", "real": "1800.00"}


def test_ver_cierre_con_centavos_que_no_se_dividen_no_pierde_ninguno(
    con_el_mes: TestClient, motor: Engine
) -> None:
    # Arrange: un archivo nuevo reemplaza al de marzo (decisión 41)
    _subir_real(
        con_el_mes,
        (("CC-1910", "333.33"), ("CC-1900", "0.01"), ("CC-1930", "500.01"), ("CC-1600", "12.34")),
    )
    _crear_linea(con_el_mes, "Alquiler", "333.33", generico="CC-1910")
    # Act
    filas = _ver_cierre(con_el_mes).json()["filas"]
    # Assert: la foto suma lo mismo que los movimientos y los montos de marzo (regla de oro 1)
    with motor.connect() as conexion:
        real = conexion.scalar(
            text(
                "SELECT sum(m.monto) FROM movimientos_reales m JOIN cargas c ON c.id = m.carga_id"
                " WHERE c.mes = 3 AND c.reemplazada_en IS NULL"
            )
        )
        presupuesto = conexion.scalar(text("SELECT sum(monto) FROM montos WHERE mes = 3"))
    assert sum(Decimal(fila["real"]) for fila in filas) == real == Decimal("845.69")
    assert sum(Decimal(fila["presupuesto"]) for fila in filas) == presupuesto
    assert presupuesto == Decimal("1523.33")


def test_ver_cierre_no_deja_fila_ni_aviso_de_lo_que_suma_cero_en_el_mes(
    con_el_mes: TestClient,
) -> None:
    # Arrange: un cargo y su reverso en el genérico del fijo, y una línea en cero en marzo
    _subir_real(con_el_mes, (("CC-1930", "200.00"), ("CC-1930", "-200.00")))
    _crear_linea(con_el_mes, "Mantenimiento", "0.00", generico="CC-1930")
    # Act
    cierre = _ver_cierre(con_el_mes).json()
    # Assert: sin monto no hay nada que repartir ni un fijo que no alcance (decisión 103)
    assert [fila for fila in cierre["filas"] if fila["origen"] == "CC-1930"] == []
    assert [aviso["generico"] for aviso in cierre["avisos"]] == ["CC-1920"]


def test_ver_cierre_del_mes_abierto_no_guarda_nada(con_el_mes: TestClient, motor: Engine) -> None:
    # Act: mientras el mes está abierto, lo calculado no se guarda (regla de oro 4)
    respuesta = _ver_cierre(con_el_mes)
    # Assert
    assert respuesta.status_code == 200
    assert (_contar(motor, "cierres"), _contar(motor, "cierres_foto")) == (0, 0)
    assert _ultimo_cerrado(motor) == 2


def test_ver_cierre_de_un_mes_cerrado_devuelve_su_foto_guardada(
    con_el_mes: TestClient, motor: Engine
) -> None:
    # Arrange: la foto de febrero, que ya no se recalcula (decisión 21)
    cierre = uuid.uuid4()
    ejecutar_sql(
        motor,
        "INSERT INTO cierres (id, empresa_id, ejercicio_id, mes, cerrado_por)"
        " SELECT :id, :c, id, 2, :analista FROM ejercicios WHERE empresa_id = :c",
        id=cierre, c=EMPRESA_C, analista=ANALISTA,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO cierres_foto (empresa_id, cierre_id, cuenta, area_id, centro, origen,"
        " destino, motivo, presupuesto, real) VALUES (:c, :id, '5204', :ti, 'CC-1920',"
        " 'CC-1920', 'CENTRALIZADO', 'SIN_REGLA', 10.00, 12.00)",
        c=EMPRESA_C, id=cierre, ti=TI,
    )
    # Act
    respuesta = _ver_cierre(con_el_mes, mes=2)
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == {
        "mes": 2, "cerrado": True,
        "filas": [_fila(TI, "CC-1920", "CC-1920", "CENTRALIZADO", "10.00", "12.00", "SIN_REGLA")],
        "avisos": [
            {
                "generico": "CC-1920", "cuenta": "5204", "motivo": "SIN_REGLA",
                "presupuesto": "10.00", "real": "12.00",
            },
        ],
        "totales": {"presupuesto": "10.00", "real": "12.00"},
    }


def test_ver_cierre_de_un_mes_posterior_al_abierto_da_409(con_el_mes: TestClient) -> None:
    # Act: los meses se cierran en orden (decisión 46)
    respuesta = _ver_cierre(con_el_mes, mes=4)
    # Assert
    assert respuesta.status_code == 409
    mensaje = "El mes 4 todavía no está abierto: el mes abierto es el 3"
    assert respuesta.json() == {"mensaje": mensaje}


@pytest.mark.parametrize("mes", [0, 13])
def test_ver_cierre_de_un_mes_que_no_existe_da_422(con_el_mes: TestClient, mes: int) -> None:
    # Act
    respuesta = _ver_cierre(con_el_mes, mes=mes)
    # Assert
    assert respuesta.status_code == 422


def test_ver_cierre_sin_el_permiso_de_cerrar_da_403(con_el_mes: TestClient, motor: Engine) -> None:
    # Arrange: el responsable ve el presupuesto y el tablero, pero no cierra (decisión 52)
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = _ver_cierre(con_el_mes, usuario=RESPONSABLE)
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso cierre.ejecutar en esta empresa"}


def _cerrar(cliente: TestClient, mes: int = 3, usuario: uuid.UUID = ANALISTA) -> Response:
    return cliente.post(
        f"{EMPRESA}/ejercicios/2027/meses/{mes}/cierre", headers=encabezado_de(usuario)
    )


def test_cerrar_el_mes_abierto_guarda_la_foto_igual_a_la_vista_previa(
    con_el_mes: TestClient, motor: Engine
) -> None:
    # Arrange: el presupuesto aprobado, con febrero cerrado (decisión 95)
    cerrar_hasta(motor, 2)
    vista_previa = _ver_cierre(con_el_mes).json()
    # Act
    respuesta = _cerrar(con_el_mes)
    # Assert: marzo queda cerrado y abril es el mes abierto (decisión 46)
    assert respuesta.status_code == 201
    assert _ver_cierre(con_el_mes).json() == {**vista_previa, "cerrado": True}
    assert (_contar(motor, "cierres"), _contar(motor, "cierres_foto")) == (1, 11)
    assert _ultimo_cerrado(motor) == 3


def test_cerrar_responde_el_resumen_del_cierre(con_el_mes: TestClient, motor: Engine) -> None:
    # Arrange
    cerrar_hasta(motor, 2)
    # Act
    resumen = _cerrar(con_el_mes).json()
    # Assert
    assert (resumen["mes"], resumen["cerrado_por"], resumen["filas"]) == (
        3, "analista@ejemplo.edu", 11,
    )
    assert resumen["cerrado_en"] is not None
    assert [aviso["generico"] for aviso in resumen["avisos"]] == ["CC-1920", "CC-1930", "CC-1940"]
    assert resumen["totales"] == {"presupuesto": "1190.00", "real": "1800.00"}


def test_cerrar_sin_el_presupuesto_aprobado_da_409(con_el_mes: TestClient, motor: Engine) -> None:
    # Act: el ejercicio sigue en borrador (decisión 95)
    respuesta = _cerrar(con_el_mes)
    # Assert
    assert respuesta.status_code == 409
    mensaje = "El presupuesto de 2027 no está aprobado: no se puede cerrar el mes"
    assert respuesta.json() == {"mensaje": mensaje}
    assert _contar(motor, "cierres") == 0


@pytest.mark.parametrize("mes", [2, 4])
def test_cerrar_un_mes_que_no_es_el_abierto_da_409(
    con_el_mes: TestClient, motor: Engine, mes: int
) -> None:
    # Arrange: los meses se cierran en orden y no se reabren (decisión 46)
    cerrar_hasta(motor, 2)
    # Act
    respuesta = _cerrar(con_el_mes, mes=mes)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": "Solo se cierra el mes abierto (3)"}


def test_cerrar_sin_lo_real_del_mes_da_409(con_el_mes: TestClient, motor: Engine) -> None:
    # Arrange: con marzo cerrado, abril no tiene archivo del real (decisión 96)
    cerrar_hasta(motor, 3)
    # Act
    respuesta = _cerrar(con_el_mes, mes=4)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": "Carga lo real del mes antes de cerrarlo"}


def test_cerrar_con_los_12_meses_cerrados_da_409(con_el_mes: TestClient, motor: Engine) -> None:
    # Arrange
    cerrar_hasta(motor, 12)
    # Act
    respuesta = _cerrar(con_el_mes, mes=12)
    # Assert
    assert respuesta.status_code == 409
    mensaje = "El ejercicio 2027 tiene los 12 meses cerrados: ya no hay mes que cerrar"
    assert respuesta.json() == {"mensaje": mensaje}


def test_cerrar_dos_veces_el_mismo_mes_da_409(con_el_mes: TestClient, motor: Engine) -> None:
    # Arrange
    cerrar_hasta(motor, 2)
    _cerrar(con_el_mes)
    # Act: un mes cerrado no se reabre (decisión 21)
    respuesta = _cerrar(con_el_mes)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": "Solo se cierra el mes abierto (4)"}
    assert _contar(motor, "cierres") == 1


def test_ver_cierre_de_un_mes_cerrado_no_cambia_aunque_cambie_la_regla(
    con_el_mes: TestClient, motor: Engine
) -> None:
    # Arrange: después de cerrar, la nube se queda sin regla
    cerrar_hasta(motor, 2)
    _cerrar(con_el_mes)
    cerrada = _ver_cierre(con_el_mes).json()
    ejecutar_sql(motor, "UPDATE reglas SET reemplazada_en = now() WHERE generico = 'CC-1900'")
    # Act
    respuesta = _ver_cierre(con_el_mes)
    # Assert: la foto no se recalcula (decisión 21)
    assert respuesta.json() == cerrada


def test_ver_cierre_de_un_mes_cerrado_guarda_el_area_del_dia_del_cierre(
    con_el_mes: TestClient, motor: Engine
) -> None:
    # Arrange: después de cerrar, CC-2100 pasa de Ventas a TI
    cerrar_hasta(motor, 2)
    _cerrar(con_el_mes)
    ejecutar_sql(motor, "UPDATE centros SET area_id = :ti WHERE codigo = 'CC-2100'", ti=TI)
    # Act
    filas = _ver_cierre(con_el_mes).json()["filas"]
    # Assert: el tablero de marzo no cambia (decisión 99)
    areas = {fila["area_id"] for fila in filas if fila["centro"] == "CC-2100"}
    assert areas == {str(VENTAS)}


def test_cargar_lo_real_de_un_mes_cerrado_sigue_rechazado(
    con_el_mes: TestClient, motor: Engine
) -> None:
    # Arrange
    cerrar_hasta(motor, 2)
    _cerrar(con_el_mes)
    # Act: lo que aparezca después entra en el mes abierto (decisión 46)
    respuesta = _mandar_real(con_el_mes, (("CC-1600", "5.00"),))
    # Assert
    assert respuesta.status_code == 422
    mensaje = "La fecha 2027-03-10 es de otro mes: el archivo es del mes 4/2027"
    assert respuesta.json()["errores"] == [{"fila": 2, "mensaje": mensaje}]


def test_cerrar_sin_el_permiso_de_cerrar_da_403(con_el_mes: TestClient, motor: Engine) -> None:
    # Arrange
    cerrar_hasta(motor, 2)
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = _cerrar(con_el_mes, usuario=RESPONSABLE)
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso cierre.ejecutar en esta empresa"}
    assert _contar(motor, "cierres") == 0
