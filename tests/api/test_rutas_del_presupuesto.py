"""Las rutas del presupuesto: ejercicios y líneas de detalle con sus 12 meses (55 y 56)."""

import uuid
from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.errores import DATOS_INVALIDOS
from tests.api.datos_de_prueba import (
    ANALISTA,
    AREA_D,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    encabezado_de,
    ejecutar_sql,
)

AREA_C = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
AREA_D_VENTAS = uuid.UUID("00000000-0000-0000-0000-0000000000d2")
AREA_D_SOPORTE = uuid.UUID("00000000-0000-0000-0000-0000000000d3")  # sub-área de TI
MIL_EN_12 = ["83.34"] * 4 + ["83.33"] * 8


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un área en C con un genérico y un específico, y dos áreas más en D."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES "
        "(:c1, :c, 'TI', 'Tecnología', NULL), (:d2, :d, 'VTA', 'Ventas', NULL), "
        "(:d3, :d, 'SOP', 'Soporte', :ti)",
        c1=AREA_C, d2=AREA_D_VENTAS, d3=AREA_D_SOPORTE, ti=AREA_D, c=EMPRESA_C, d=EMPRESA_D,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) VALUES "
        "(:c, 'CC-1920', 'Nube compartida', 'GENERICO', :c1), "
        "(:c, 'CC-1600', 'Tecnología', 'ESPECIFICO', :c1)",
        c=EMPRESA_C, c1=AREA_C,
    )
    yield cliente


def _ruta(resto: str = "", empresa: uuid.UUID = EMPRESA_C) -> str:
    return f"/api/empresas/{empresa}/ejercicios{resto}"


def _crear_ejercicio(
    cliente: TestClient, anio: int = 2027, usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(_ruta(empresa=empresa), json={"anio": anio}, headers=encabezado_de(usuario))


def _crear_linea(cliente: TestClient, **cambios: object) -> Response:
    cuerpo = {"cuenta": "5204", "descripcion": "Licencias de diseño", "area_id": str(AREA_C)}
    cuerpo["total"] = "1000.00"
    cuerpo.update(cambios)
    cuerpo = {clave: valor for clave, valor in cuerpo.items() if valor is not None}
    return cliente.post(_ruta("/2027/lineas"), json=cuerpo, headers=encabezado_de(ANALISTA))


def _aprobar_a_mano(motor: Engine) -> None:
    ejecutar_sql(
        motor, "UPDATE ejercicios SET estado = 'APROBADO', aprobado_en = now() WHERE anio = 2027"
    )


def test_crear_ejercicio_queda_en_borrador_sin_meses_cerrados(cliente: TestClient) -> None:
    # Act
    respuesta = _crear_ejercicio(cliente)
    # Assert
    cuerpo = respuesta.json()
    assert respuesta.status_code == 201
    assert uuid.UUID(cuerpo.pop("id"))
    assert cuerpo == {"anio": 2027, "estado": "BORRADOR", "ultimo_mes_cerrado": 0}


def test_crear_ejercicio_repetido_devuelve_409(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    # Act
    respuesta = _crear_ejercicio(cliente)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": "Ya existe el ejercicio 2027"}


@pytest.mark.parametrize("anio", [1999, 2101])
def test_crear_ejercicio_con_un_anio_fuera_de_rango_devuelve_422(
    cliente: TestClient, anio: int
) -> None:
    # Act
    respuesta = _crear_ejercicio(cliente, anio=anio)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": DATOS_INVALIDOS})


def test_crear_ejercicio_sin_el_permiso_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable solo ve el presupuesto (decisión 52)
    respuesta = _crear_ejercicio(cliente, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso presupuesto.editar en esta empresa"}


def test_listar_ejercicios_los_ordena_por_anio(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente, anio=2028)
    _crear_ejercicio(cliente, anio=2027)
    # Act
    respuesta = cliente.get(_ruta(), headers=encabezado_de(ANALISTA))
    # Assert
    assert [ejercicio["anio"] for ejercicio in respuesta.json()] == [2027, 2028]


def test_crear_linea_con_el_total_lo_reparte_en_12_meses(con_catalogo: TestClient) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo)
    # Assert
    cuerpo = respuesta.json()
    assert respuesta.status_code == 201
    assert uuid.UUID(cuerpo.pop("id"))
    assert cuerpo == {
        "cuenta": "5204", "descripcion": "Licencias de diseño", "area_id": str(AREA_C),
        "generico": None, "montos": MIL_EN_12, "total": "1000.00",
    }


def test_crear_linea_con_los_12_meses_los_guarda_tal_cual(con_catalogo: TestClient) -> None:
    # Arrange: el aguinaldo cae en diciembre
    _crear_ejercicio(con_catalogo)
    montos = ["100.00"] * 11 + ["1100.00"]
    # Act
    cuerpo = _crear_linea(con_catalogo, total=None, montos=montos).json()
    # Assert
    assert (cuerpo["montos"], cuerpo["total"]) == (montos, "2200.00")


@pytest.mark.parametrize(
    "cambios",
    [{"total": None}, {"montos": ["10.00"] * 12}],
)
def test_crear_linea_sin_total_ni_meses_o_con_los_dos_devuelve_422(
    con_catalogo: TestClient, cambios: dict[str, object]
) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, **cambios)
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": "Manda el total del año o los 12 meses, uno de los dos"}


@pytest.mark.parametrize(
    "cambios",
    [{"total": None, "montos": ["10.00"] * 11}, {"total": "10.001"}, {"descripcion": "   "}],
)
def test_crear_linea_con_meses_que_no_son_12_o_datos_mal_formados_devuelve_422(
    con_catalogo: TestClient, cambios: dict[str, object]
) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, **cambios)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": DATOS_INVALIDOS})


@pytest.mark.parametrize(
    ("cambios", "mensaje"),
    [
        ({"total": None, "montos": ["100.00"] * 2 + ["-0.01"] + ["100.00"] * 9},
         "El monto de marzo no puede ser negativo"),
        ({"total": "-1200.00"}, "El total del año no puede ser negativo"),
    ],
)
def test_crear_linea_con_un_monto_negativo_devuelve_422(
    con_catalogo: TestClient, cambios: dict[str, object], mensaje: str
) -> None:
    # Arrange: el signo lo pone la naturaleza de la cuenta (decisión 127)
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, **cambios)
    # Assert
    assert respuesta.status_code == 422
    assert mensaje in respuesta.json()["mensaje"]


def test_crear_linea_en_un_ejercicio_que_no_existe_devuelve_404(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _crear_linea(con_catalogo)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": "No existe el ejercicio 2027"}


def test_crear_linea_en_un_ejercicio_aprobado_devuelve_409(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: el original ya no se edita (decisión 31)
    _crear_ejercicio(con_catalogo)
    _aprobar_a_mano(motor)
    # Act
    respuesta = _crear_linea(con_catalogo)
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {
        "mensaje": "El ejercicio 2027 ya está aprobado: lo que cambie entra como ajuste"
    }


@pytest.mark.parametrize(
    ("cuenta", "mensaje"),
    [
        ("9999", "La cuenta 9999 no está en el catálogo"),
        ("5", "La cuenta 5 no recibe presupuesto"),  # de grupo
        ("5299", "La cuenta 5299 no recibe presupuesto"),  # inactiva
    ],
)
def test_crear_linea_con_una_cuenta_que_no_recibe_presupuesto_devuelve_422(
    con_catalogo: TestClient, cuenta: str, mensaje: str
) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, cuenta=cuenta)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_linea_con_el_area_de_otra_empresa_devuelve_422(con_catalogo: TestClient) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, area_id=str(AREA_D))
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": f"El área {AREA_D} no es de esta empresa"}


@pytest.mark.parametrize("generico", ["CC-1600", "CC-9999"])
def test_crear_linea_con_un_centro_que_no_es_generico_devuelve_422(
    con_catalogo: TestClient, generico: str
) -> None:
    # Arrange: CC-1600 es específico y CC-9999 no existe
    _crear_ejercicio(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, generico=generico)
    # Assert
    mensaje = f"El centro {generico} no es un genérico activo de esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_linea_con_un_generico_inactivo_devuelve_422(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: la misma regla que la importación (decisiones 74 y 86)
    _crear_ejercicio(con_catalogo)
    ejecutar_sql(motor, "UPDATE centros SET activo = false WHERE codigo = 'CC-1920'")
    # Act
    respuesta = _crear_linea(con_catalogo, generico="CC-1920")
    # Assert
    mensaje = "El centro CC-1920 no es un genérico activo de esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_linea_de_un_ingreso_con_generico_devuelve_422(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: los ingresos no se reparten (decisión 85)
    _crear_ejercicio(con_catalogo)
    ejecutar_sql(
        motor,
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle, activa)"
        " VALUES (:c, '4101', 'Ventas de contado', 'INGRESO', true, true)",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _crear_linea(con_catalogo, cuenta="4101", generico="CC-1920")
    # Assert
    mensaje = "La cuenta 4101 no se reparte: su línea no lleva genérico"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_linea_de_un_gasto_compartido_guarda_su_generico(con_catalogo: TestClient) -> None:
    # Arrange: la regla del genérico la reparte (decisión 29)
    _crear_ejercicio(con_catalogo)
    # Act
    cuerpo = _crear_linea(con_catalogo, generico="CC-1920").json()
    # Assert
    assert cuerpo["generico"] == "CC-1920"


def test_crear_linea_repetida_devuelve_409(con_catalogo: TestClient) -> None:
    # Arrange: misma cuenta, descripción y responsable (decisión 35)
    _crear_ejercicio(con_catalogo)
    _crear_linea(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, total="5.00")
    # Assert
    mensaje = "Ya hay una línea 5204 «Licencias de diseño» de esa área en el ejercicio 2027"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_crear_linea_sin_el_permiso_devuelve_403(con_catalogo: TestClient) -> None:
    # Act
    respuesta = con_catalogo.post(
        _ruta("/2027/lineas", empresa=EMPRESA_D),
        json={"cuenta": "4101", "descripcion": "Ventas", "area_id": str(AREA_D), "total": "1.00"},
        headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso presupuesto.editar en esta empresa"}


def test_listar_lineas_trae_sus_12_meses_y_el_total(con_catalogo: TestClient) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    creada = _crear_linea(con_catalogo).json()
    # Act
    respuesta = con_catalogo.get(_ruta("/2027/lineas"), headers=encabezado_de(ANALISTA))
    # Assert
    assert respuesta.json() == [creada]


def _sembrar_lineas_de_d(motor: Engine) -> None:
    """Un ejercicio de D con una línea en TI, otra en su sub-área Soporte y otra en Ventas."""
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:d, 2027)", d=EMPRESA_D)
    ejecutar_sql(
        motor,
        "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id) "
        "SELECT :d, id, '4101', nombre, area FROM ejercicios, "
        "(VALUES ('TI', CAST(:ti AS uuid)), ('Soporte', CAST(:sop AS uuid)), "
        "('Ventas', CAST(:vta AS uuid))) AS l(nombre, area) WHERE empresa_id = :d",
        d=EMPRESA_D, ti=AREA_D, sop=AREA_D_SOPORTE, vta=AREA_D_VENTAS,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO montos (linea_id, mes, empresa_id, monto) "
        "SELECT id, mes, empresa_id, 10.00 FROM lineas, generate_series(1, 12) AS mes "
        "WHERE empresa_id = :d",
        d=EMPRESA_D,
    )


def test_listar_lineas_del_responsable_solo_trae_sus_areas_y_sub_areas(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable es de TI (decisión 52)
    _sembrar_lineas_de_d(motor)
    # Act
    respuesta = con_catalogo.get(
        _ruta("/2027/lineas", empresa=EMPRESA_D), headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert sorted(linea["descripcion"] for linea in respuesta.json()) == ["Soporte", "TI"]
    assert respuesta.json()[0]["total"] == "120.00"


def _reemplazar_montos(
    cliente: TestClient, linea_id: str, montos: list[str], usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.put(
        _ruta(f"/2027/lineas/{linea_id}/montos", empresa=empresa),
        json={"montos": montos}, headers=encabezado_de(usuario),
    )


def _aprobar(
    cliente: TestClient, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C
) -> Response:
    return cliente.post(_ruta("/2027/aprobar", empresa=empresa), headers=encabezado_de(usuario))


def test_reemplazar_montos_cambia_los_12_meses_de_la_linea(con_catalogo: TestClient) -> None:
    # Arrange: se capturó el total y después se mueve el aguinaldo a diciembre
    _crear_ejercicio(con_catalogo)
    linea_id = _crear_linea(con_catalogo).json()["id"]
    montos = ["100.00"] * 11 + ["1100.00"]
    # Act
    respuesta = _reemplazar_montos(con_catalogo, linea_id, montos)
    # Assert
    lineas = con_catalogo.get(_ruta("/2027/lineas"), headers=encabezado_de(ANALISTA)).json()
    assert (respuesta.status_code, respuesta.json()["total"]) == (200, "2200.00")
    assert lineas[0]["montos"] == montos


def test_reemplazar_montos_en_un_ejercicio_aprobado_devuelve_409(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    linea_id = _crear_linea(con_catalogo).json()["id"]
    _aprobar_a_mano(motor)
    # Act
    respuesta = _reemplazar_montos(con_catalogo, linea_id, ["1.00"] * 12)
    # Assert
    mensaje = "El ejercicio 2027 ya está aprobado: lo que cambie entra como ajuste"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_reemplazar_montos_de_una_linea_que_no_existe_devuelve_404(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    linea_id = uuid.uuid4()
    # Act
    respuesta = _reemplazar_montos(cliente, str(linea_id), ["1.00"] * 12)
    # Assert
    mensaje = f"No existe la línea {linea_id} en el ejercicio 2027"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_reemplazar_montos_que_no_son_12_devuelve_422(con_catalogo: TestClient) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    linea_id = _crear_linea(con_catalogo).json()["id"]
    # Act
    respuesta = _reemplazar_montos(con_catalogo, linea_id, ["1.00"] * 13)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": DATOS_INVALIDOS})


def test_reemplazar_montos_con_un_mes_negativo_devuelve_422(con_catalogo: TestClient) -> None:
    # Arrange: la misma regla que la importación (decisión 127)
    _crear_ejercicio(con_catalogo)
    linea_id = _crear_linea(con_catalogo).json()["id"]
    # Act
    respuesta = _reemplazar_montos(con_catalogo, linea_id, ["100.00"] * 11 + ["-100.00"])
    # Assert
    assert respuesta.status_code == 422
    assert "El monto de diciembre no puede ser negativo" in respuesta.json()["mensaje"]


def test_reemplazar_montos_sin_el_permiso_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = _reemplazar_montos(
        cliente, str(uuid.uuid4()), ["1.00"] * 12, usuario=RESPONSABLE, empresa=EMPRESA_D
    )
    # Assert
    mensaje = "Te falta el permiso presupuesto.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def test_aprobar_ejercicio_lo_deja_aprobado_con_quien_y_cuando(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _listo_para_aprobar(con_catalogo)
    # Act
    respuesta = _aprobar(con_catalogo)
    # Assert
    with motor.connect() as conexion:
        aprobado_por, aprobado_en = conexion.execute(
            text("SELECT aprobado_por, aprobado_en FROM ejercicios WHERE empresa_id = :c"),
            {"c": EMPRESA_C},
        ).one()
    assert (respuesta.status_code, respuesta.json()["estado"]) == (200, "APROBADO")
    assert (aprobado_por, aprobado_en is not None) == (ANALISTA, True)


def test_aprobar_un_ejercicio_ya_aprobado_devuelve_409(con_catalogo: TestClient) -> None:
    # Arrange
    _listo_para_aprobar(con_catalogo)
    _aprobar(con_catalogo)
    # Act
    respuesta = _aprobar(con_catalogo)
    # Assert
    mensaje = "El ejercicio 2027 ya está aprobado: lo que cambie entra como ajuste"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_aprobar_un_ejercicio_que_no_existe_devuelve_404(cliente: TestClient) -> None:
    # Act
    respuesta = _aprobar(cliente)
    # Assert
    mensaje = "No existe el ejercicio 2027"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_aprobar_sin_el_permiso_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable no aprueba (decisión 52)
    respuesta = _aprobar(cliente, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso presupuesto.aprobar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def test_aprobar_y_despues_crear_una_linea_devuelve_409(con_catalogo: TestClient) -> None:
    # Arrange: desde que se aprueba, el original ya no se edita (decisión 31)
    _listo_para_aprobar(con_catalogo)
    _aprobar(con_catalogo)
    # Act
    respuesta = _crear_linea(con_catalogo, descripcion="Otra línea")
    # Assert
    mensaje = "El ejercicio 2027 ya está aprobado: lo que cambie entra como ajuste"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_crear_linea_con_un_area_inactiva_devuelve_422(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: el área se inactivó (decisión 58)
    _crear_ejercicio(con_catalogo)
    ejecutar_sql(motor, "UPDATE areas SET activa = false WHERE id = :a", a=AREA_C)
    # Act
    respuesta = _crear_linea(con_catalogo)
    # Assert
    mensaje = "El área TI está inactiva: ya no recibe líneas nuevas"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def _borrar_linea(
    cliente: TestClient, linea_id: str, usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.delete(
        _ruta(f"/2027/lineas/{linea_id}", empresa=empresa), headers=encabezado_de(usuario)
    )


def _contar(motor: Engine, tabla: str) -> int:
    consulta = text(f"SELECT count(*) FROM {tabla} WHERE empresa_id = :c")
    with motor.connect() as conexion:
        return conexion.scalar(consulta, {"c": EMPRESA_C})


def test_borrar_linea_en_borrador_la_quita_con_sus_montos(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange (decisión 59)
    _crear_ejercicio(con_catalogo)
    linea_id = _crear_linea(con_catalogo).json()["id"]
    # Act
    respuesta = _borrar_linea(con_catalogo, linea_id)
    # Assert
    assert respuesta.status_code == 204
    assert (_contar(motor, "lineas"), _contar(motor, "montos")) == (0, 0)


def test_borrar_linea_en_un_ejercicio_aprobado_devuelve_409(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    linea_id = _crear_linea(con_catalogo).json()["id"]
    _aprobar_a_mano(motor)
    # Act
    respuesta = _borrar_linea(con_catalogo, linea_id)
    # Assert
    mensaje = "El ejercicio 2027 ya está aprobado: lo que cambie entra como ajuste"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_borrar_una_linea_que_no_existe_devuelve_404(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    linea_id = uuid.uuid4()
    # Act
    respuesta = _borrar_linea(cliente, str(linea_id))
    # Assert
    mensaje = f"No existe la línea {linea_id} en el ejercicio 2027"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_borrar_linea_sin_el_permiso_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = _borrar_linea(cliente, str(uuid.uuid4()), usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso presupuesto.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def _definir_periodos(
    cliente: TestClient, cuerpo: dict[str, object], usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.put(
        _ruta("/2027/periodos", empresa=empresa), json=cuerpo, headers=encabezado_de(usuario)
    )


def _listar_periodos(cliente: TestClient) -> list[dict[str, int]]:
    return cliente.get(_ruta("/2027/periodos"), headers=encabezado_de(ANALISTA)).json()


def test_definir_periodos_con_una_opcion_rapida_guarda_sus_rangos(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    # Act
    respuesta = _definir_periodos(cliente, {"opcion": "CUATRIMESTRAL"})
    # Assert
    esperado = [
        {"mes_desde": 1, "mes_hasta": 4},
        {"mes_desde": 5, "mes_hasta": 8},
        {"mes_desde": 9, "mes_hasta": 12},
    ]
    assert (respuesta.status_code, respuesta.json()) == (200, esperado)
    assert _listar_periodos(cliente) == esperado


def test_definir_periodos_propios_los_guarda_ordenados(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    # Act
    _definir_periodos(cliente, {"periodos": [[7, 12], [1, 6]]})
    # Assert
    esperado = [{"mes_desde": 1, "mes_hasta": 6}, {"mes_desde": 7, "mes_hasta": 12}]
    assert _listar_periodos(cliente) == esperado


def test_definir_periodos_reemplaza_los_que_habia(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    _definir_periodos(cliente, {"opcion": "ANUAL"})
    # Act
    _definir_periodos(cliente, {"opcion": "MENSUAL"})
    # Assert
    assert [periodo["mes_desde"] for periodo in _listar_periodos(cliente)] == list(range(1, 13))


def test_listar_periodos_sin_definir_devuelve_una_lista_vacia(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    # Act / Assert
    assert _listar_periodos(cliente) == []


@pytest.mark.parametrize(
    ("periodos", "mensaje"),
    [
        ([], "Tiene que haber al menos un período"),
        ([[1, 6], [6, 12]], "Los períodos se traslapan"),
        ([[1, 6]], "Los períodos tienen que cubrir los 12 meses"),
    ],
)
def test_definir_periodos_que_no_agrupan_bien_los_12_meses_devuelve_422(
    cliente: TestClient, periodos: list[list[int]], mensaje: str
) -> None:
    # Arrange: el mensaje es el de validar_periodos (decisión 33)
    _crear_ejercicio(cliente)
    # Act
    respuesta = _definir_periodos(cliente, {"periodos": periodos})
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


@pytest.mark.parametrize("cuerpo", [{}, {"opcion": "ANUAL", "periodos": [[1, 12]]}])
def test_definir_periodos_sin_opcion_ni_periodos_o_con_los_dos_devuelve_422(
    cliente: TestClient, cuerpo: dict[str, object]
) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    # Act
    respuesta = _definir_periodos(cliente, cuerpo)
    # Assert
    mensaje = "Manda una opción rápida o los períodos, uno de los dos"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_definir_periodos_con_una_opcion_que_no_existe_devuelve_422(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    # Act
    respuesta = _definir_periodos(cliente, {"opcion": "QUINCENAL"})
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": DATOS_INVALIDOS})


def test_definir_periodos_en_un_ejercicio_aprobado_devuelve_409(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: al aprobar quedan fijos (decisión 33)
    _crear_ejercicio(cliente)
    _aprobar_a_mano(motor)
    # Act
    respuesta = _definir_periodos(cliente, {"opcion": "ANUAL"})
    # Assert
    assert respuesta.status_code == 409


def test_definir_periodos_sin_el_permiso_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = _definir_periodos(
        cliente, {"opcion": "ANUAL"}, usuario=RESPONSABLE, empresa=EMPRESA_D
    )
    # Assert
    mensaje = "Te falta el permiso presupuesto.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def _listo_para_aprobar(cliente: TestClient) -> None:
    """Un ejercicio con una línea y sus períodos: lo que pide aprobar (decisión 60)."""
    _crear_ejercicio(cliente)
    _crear_linea(cliente)
    _definir_periodos(cliente, {"opcion": "ANUAL"})


def test_aprobar_sin_lineas_devuelve_422(cliente: TestClient) -> None:
    # Arrange
    _crear_ejercicio(cliente)
    _definir_periodos(cliente, {"opcion": "ANUAL"})
    # Act
    respuesta = _aprobar(cliente)
    # Assert
    mensaje = "No se puede aprobar el ejercicio 2027 sin líneas"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_aprobar_sin_periodos_devuelve_422(con_catalogo: TestClient) -> None:
    # Arrange
    _crear_ejercicio(con_catalogo)
    _crear_linea(con_catalogo)
    # Act
    respuesta = _aprobar(con_catalogo)
    # Assert
    mensaje = "No se puede aprobar el ejercicio 2027. Tiene que haber al menos un período"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_aprobar_con_periodos_que_no_cubren_los_12_meses_devuelve_422(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: un período guardado sin pasar por la API
    _crear_ejercicio(con_catalogo)
    _crear_linea(con_catalogo)
    ejecutar_sql(
        motor,
        "INSERT INTO periodos (empresa_id, ejercicio_id, mes_desde, mes_hasta) "
        "SELECT empresa_id, id, 1, 6 FROM ejercicios WHERE empresa_id = :c",
        c=EMPRESA_C,
    )
    # Act
    respuesta = _aprobar(con_catalogo)
    # Assert
    mensaje = "No se puede aprobar el ejercicio 2027. Los períodos tienen que cubrir los 12 meses"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})
