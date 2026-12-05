"""Las reglas de distribución por versiones (decisiones 12, 13, 42, 43, 79, 81, 84 a 87 y 93)."""

import uuid
from collections.abc import Callable, Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine, text

from backend.bases import NO_RECIBE
from tests.api.datos_de_prueba import (
    ANALISTA,
    EMPRESA_C,
    EMPRESA_D,
    RESPONSABLE,
    cerrar_hasta,
    encabezado_de,
    ejecutar_sql,
    sembrar_un_responsable_en_c,
)

TI = uuid.UUID("00000000-0000-0000-0000-0000000000c1")
CENTROS = (
    ("CC-1600", "ESPECIFICO", True),
    ("CC-1700", "INSTITUCIONAL", True),
    ("CC-1800", "ESPECIFICO", False),
    ("CC-1900", "GENERICO", True),
    ("CC-1950", "GENERICO", False),
    ("CC-4100", "CEBE", True),
)
NO_SE_REPARTE = "no se reparte: tiene que ser de gasto o de costo, de detalle y activa"


@pytest.fixture
def con_catalogo(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un centro de cada clase, una cuenta de ingreso y el ejercicio 2027 en la empresa C."""
    ejecutar_sql(
        motor, "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:ti, :c, 'TI', 'TI')",
        ti=TI, c=EMPRESA_C,
    )
    for codigo, tipo, activo in CENTROS:
        ejecutar_sql(
            motor,
            "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id, activo) "
            "VALUES (:c, :codigo, :codigo, :tipo, :ti, :activo)",
            c=EMPRESA_C, codigo=codigo, tipo=tipo, ti=TI, activo=activo,
        )
    ejecutar_sql(
        motor,
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle) "
        "VALUES (:c, '4101', 'Ventas', 'INGRESO', true)",
        c=EMPRESA_C,
    )
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2027)", c=EMPRESA_C)
    yield cliente


def _regla(**cambios: Any) -> dict[str, Any]:
    """La nube del genérico: un fijo y el resto en dos pedazos que van enteros (13 y 43)."""
    regla = {
        "generico": "CC-1900", "cuenta": "5204", "mes_desde": 3,
        "fijos": [{"centro": "CC-1700", "monto": "100.00"}],
        "pedazos": [
            {"porcentaje": "60", "centro": "CC-1600"}, {"porcentaje": "40", "centro": "CC-1700"},
        ],
    }
    return {**regla, **cambios}


def _crear_regla(
    cliente: TestClient, regla: dict[str, Any], usuario: uuid.UUID = ANALISTA,
    empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/ejercicios/2027/reglas", json=regla,
        headers=encabezado_de(usuario),
    )


def _vigentes_y_todas(motor: Engine) -> tuple[int, int]:
    with motor.connect() as conexion:
        fila = conexion.execute(
            text("SELECT count(*) FILTER (WHERE reemplazada_en IS NULL), count(*) FROM reglas")
        ).one()
    return fila[0], fila[1]


def test_crear_regla_guarda_sus_fijos_y_sus_pedazos(con_catalogo: TestClient) -> None:
    # Act
    respuesta = _crear_regla(con_catalogo, _regla())
    # Assert
    regla = respuesta.json()
    assert respuesta.status_code == 201
    assert (regla["generico"], regla["cuenta"], regla["mes_desde"], regla["creada_por"]) == (
        "CC-1900", "5204", 3, "analista@ejemplo.edu",
    )
    assert regla["reemplazada_en"] is None
    assert regla["fijos"] == [{"centro": "CC-1700", "monto": "100.00"}]
    assert regla["pedazos"] == _regla()["pedazos"]


def test_crear_regla_del_mismo_mes_deja_la_anterior_como_reemplazada(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _crear_regla(con_catalogo, _regla())
    # Act: cambiar el fijo es una versión nueva (decisiones 78 y 79)
    _crear_regla(con_catalogo, _regla(fijos=[{"centro": "CC-1700", "monto": "150.00"}]))
    # Assert
    assert _vigentes_y_todas(motor) == (1, 2)


def test_crear_regla_de_un_mes_anterior_no_toca_las_siguientes(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange
    _crear_regla(con_catalogo, _regla(mes_desde=9))
    # Act: la de julio vale hasta agosto (decisión 84)
    _crear_regla(con_catalogo, _regla(mes_desde=7))
    # Assert
    assert _vigentes_y_todas(motor) == (2, 2)


@pytest.mark.parametrize(
    ("cambios", "mensaje"),
    [
        ({"generico": "CC-1600"}, "El centro CC-1600 no es un genérico activo de esta empresa"),
        ({"generico": "CC-1950"}, "El centro CC-1950 no es un genérico activo de esta empresa"),
        ({"cuenta": "9999"}, "La cuenta 9999 no está en el catálogo"),
        ({"cuenta": "4101"}, f"La cuenta 4101 {NO_SE_REPARTE}"),
        ({"cuenta": "5"}, f"La cuenta 5 {NO_SE_REPARTE}"),
        ({"cuenta": "5299"}, f"La cuenta 5299 {NO_SE_REPARTE}"),
        ({"fijos": [{"centro": "CC-1900", "monto": "1.00"}]}, f"El centro CC-1900 {NO_RECIBE}"),
        # un CeBe es de ingresos y no recibe, ni en un fijo ni en un pedazo (decisión 91)
        ({"fijos": [{"centro": "CC-4100", "monto": "1.00"}]}, f"El centro CC-4100 {NO_RECIBE}"),
        (
            {"pedazos": [{"porcentaje": "100", "centro": "CC-4100"}]},
            f"El centro CC-4100 {NO_RECIBE}",
        ),
        (
            {"pedazos": [{"porcentaje": "100", "centro": "CC-1800"}]},
            "El centro CC-1800 no existe o está inactivo",
        ),
    ],
)
def test_crear_regla_con_un_centro_o_una_cuenta_que_no_sirve_devuelve_422(
    con_catalogo: TestClient, cambios: dict[str, Any], mensaje: str
) -> None:
    # Act
    respuesta = _crear_regla(con_catalogo, _regla(**cambios))
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


@pytest.mark.parametrize(
    ("cambios", "mensaje"),
    [
        ({"pedazos": []}, "La regla necesita al menos un pedazo"),
        (
            {"pedazos": [{"porcentaje": "90", "centro": "CC-1600"}]},
            "Los porcentajes tienen que sumar 100 y suman 90",
        ),
        (
            {"fijos": [{"centro": "CC-1700", "monto": "1"}, {"centro": "CC-1700", "monto": "2"}]},
            "Un Centro de Costo Repetido en los fijos",
        ),
        (
            {"fijos": [{"centro": "CC-1700", "monto": "1.005"}]},
            "El monto fijo de CC-1700 no puede tener mas de 2 decimales",
        ),
    ],
)
def test_crear_regla_con_la_estructura_mal_devuelve_422_con_el_mensaje_del_dominio(
    con_catalogo: TestClient, cambios: dict[str, Any], mensaje: str
) -> None:
    # Act: la estructura la valida validar_regla, la misma del cierre
    respuesta = _crear_regla(con_catalogo, _regla(**cambios))
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_regla_desde_un_mes_cerrado_devuelve_422(
    con_catalogo: TestClient, motor: Engine
) -> None:
    # Arrange: la regla vale desde marzo, que ya tiene su foto (decisiones 21 y 46)
    cerrar_hasta(motor, 3)
    # Act
    respuesta = _crear_regla(con_catalogo, _regla())
    # Assert: una versión vale desde un mes abierto (decisión 79)
    mensaje = "El mes 3 ya está cerrado: una versión nueva vale desde el mes abierto (4)"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_crear_regla_sin_reglas_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable no edita las reglas (decisión 83)
    respuesta = _crear_regla(cliente, _regla(), usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    mensaje = "Te falta el permiso reglas.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def _empleados(cliente: TestClient) -> str:
    return cliente.post(
        f"/api/empresas/{EMPRESA_C}/bases", json={"nombre": "Empleados"},
        headers=encabezado_de(ANALISTA),
    ).json()["id"]


def _por_base(base_id: str, toda_la_base: bool, destinos: list[str]) -> dict[str, Any]:
    return {
        "porcentaje": "100", "base_id": base_id, "toda_la_base": toda_la_base,
        "destinos": destinos,
    }


@pytest.mark.parametrize(
    ("toda_la_base", "destinos"), [(True, []), (False, ["CC-1600", "CC-1700"])]
)
def test_crear_regla_con_un_pedazo_que_se_reparte_por_una_base(
    con_catalogo: TestClient, toda_la_base: bool, destinos: list[str]
) -> None:
    # Arrange: toda la base o solo algunos destinos (decisión 80)
    pedazos = [_por_base(_empleados(con_catalogo), toda_la_base, destinos)]
    # Act
    respuesta = _crear_regla(con_catalogo, _regla(fijos=[], pedazos=pedazos))
    # Assert
    assert (respuesta.status_code, respuesta.json()["pedazos"]) == (201, pedazos)


@pytest.mark.parametrize(
    ("pedazo", "mensaje"),
    [
        (
            {"porcentaje": "100"},
            "Un pedazo va entero a un centro o se reparte por una base: uno de los dos",
        ),
        (
            {"porcentaje": "100", "centro": "CC-1600", "base_id": "{base}"},
            "Un pedazo va entero a un centro o se reparte por una base: uno de los dos",
        ),
        (
            _por_base("{base}", True, ["CC-1600"]),
            "Un pedazo con toda la base no lleva destinos",
        ),
        (
            _por_base("{base}", False, []),
            "Un pedazo con algunos destinos de la base necesita al menos uno",
        ),
        (
            _por_base(str(uuid.UUID(int=1)), True, []),
            f"No existe la base {uuid.UUID(int=1)}",
        ),
        (_por_base("{base}", False, ["CC-1900"]), f"El centro CC-1900 {NO_RECIBE}"),
        (
            _por_base("{base}", False, ["CC-1600", "CC-1600"]),
            "Un Centro de Costo Repetido en un pedazo",
        ),
    ],
)
def test_crear_regla_con_un_pedazo_por_base_que_no_sirve_devuelve_422(
    con_catalogo: TestClient, pedazo: dict[str, Any], mensaje: str
) -> None:
    # Arrange: {base} es la base que se acaba de crear
    base_id = _empleados(con_catalogo)
    if "base_id" in pedazo:
        pedazo = {**pedazo, "base_id": pedazo["base_id"].format(base=base_id)}
    # Act
    respuesta = _crear_regla(con_catalogo, _regla(fijos=[], pedazos=[pedazo]))
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def _reglas(
    cliente: TestClient, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C
) -> Response:
    return cliente.get(
        f"/api/empresas/{empresa}/ejercicios/2027/reglas", headers=encabezado_de(usuario)
    )


def test_listar_reglas_trae_las_vigentes_y_las_reemplazadas_con_sus_pedazos(
    con_catalogo: TestClient,
) -> None:
    # Arrange: dos versiones del mismo mes; la nueva reparte por algunos destinos de una base
    _crear_regla(con_catalogo, _regla())
    pedazos = [_por_base(_empleados(con_catalogo), False, ["CC-1600", "CC-1700"])]
    nueva = _crear_regla(con_catalogo, _regla(fijos=[], pedazos=pedazos)).json()
    # Act
    reglas = _reglas(con_catalogo).json()
    # Assert: en el mismo mes la vigente primero, y la anterior se sigue viendo (decisión 79)
    assert reglas[0] == nueva
    assert reglas[1]["reemplazada_en"] is not None
    assert (reglas[1]["fijos"], reglas[1]["pedazos"]) == (_regla()["fijos"], _regla()["pedazos"])


def test_listar_reglas_lo_puede_quien_ve_el_tablero(cliente: TestClient, motor: Engine) -> None:
    # Arrange: el responsable tiene tablero.ver, pero no reglas.editar (decisión 87)
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:d, 2027)", d=EMPRESA_D)
    # Act
    respuesta = _reglas(cliente, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (200, [])


@pytest.fixture
def con_un_responsable(con_catalogo: TestClient, motor: Engine) -> TestClient:
    sembrar_un_responsable_en_c(motor)
    return con_catalogo


def _base_con(cliente: TestClient, nombre: str, centros: list[str]) -> str:
    base_id = cliente.post(
        f"/api/empresas/{EMPRESA_C}/bases", json={"nombre": nombre},
        headers=encabezado_de(ANALISTA),
    ).json()["id"]
    _version_de_enero(cliente, base_id, centros)
    return base_id


def _version_de_enero(cliente: TestClient, base_id: str, centros: list[str]) -> None:
    """Cada centro vale 1; si ya había una vigente desde enero, queda reemplazada."""
    cliente.post(
        f"/api/empresas/{EMPRESA_C}/ejercicios/2027/bases/{base_id}/vigencias",
        json={"mes_desde": 1, "valores": [{"destino": centro, "valor": "1"} for centro in centros]},
        headers=encabezado_de(ANALISTA),
    )


def _una_que_le_reparte_y_otra_no(cliente: TestClient, cambios: dict[str, Any]) -> None:
    """La de marzo le reparte al CC-2600 del responsable; la de enero, por una base sin él."""
    metros = _base_con(cliente, "Metros", ["CC-1600", "CC-1700"])
    _crear_regla(cliente, _regla(mes_desde=1, fijos=[], pedazos=[_por_base(metros, True, [])]))
    _crear_regla(cliente, _regla(**cambios))


# Cada forma en que una regla le reparte algo a un centro (decisión 87).
LE_REPARTE: dict[str, Callable[[str], dict[str, Any]]] = {
    "por un pedazo entero": lambda _: {
        "pedazos": [
            {"porcentaje": "60", "centro": "CC-1600"}, {"porcentaje": "40", "centro": "CC-2600"},
        ],
    },
    "por un fijo": lambda _: {"fijos": [{"centro": "CC-2600", "monto": "100.00"}]},
    "por un destino de la base": lambda base: {
        "fijos": [], "pedazos": [_por_base(base, False, ["CC-1600", "CC-2600"])],
    },
    "por toda la base": lambda base: {"fijos": [], "pedazos": [_por_base(base, True, [])]},
}


@pytest.mark.parametrize("le_reparte", LE_REPARTE.values(), ids=LE_REPARTE.keys())
def test_listar_reglas_al_responsable_le_muestra_solo_las_que_le_reparten(
    con_un_responsable: TestClient, le_reparte: Callable[[str], dict[str, Any]]
) -> None:
    # Arrange: el CC-2600 tiene valor en la base Empleados
    empleados = _base_con(con_un_responsable, "Empleados", ["CC-1600", "CC-2600"])
    _una_que_le_reparte_y_otra_no(con_un_responsable, le_reparte(empleados))
    # Act
    reglas = _reglas(con_un_responsable, usuario=RESPONSABLE).json()
    # Assert
    assert [regla["mes_desde"] for regla in reglas] == [3]


def test_listar_reglas_al_responsable_se_la_muestra_completa(
    con_un_responsable: TestClient,
) -> None:
    # Arrange: un fijo y un pedazo van a TI, y el otro pedazo a su CC-2600
    regla = _regla(**LE_REPARTE["por un pedazo entero"](""))
    creada = _crear_regla(con_un_responsable, regla).json()
    # Act
    reglas = _reglas(con_un_responsable, usuario=RESPONSABLE).json()
    # Assert: con los porcentajes de todos, para que entienda por qué le tocó su parte
    assert reglas == [creada]


def test_listar_reglas_por_toda_la_base_mira_solo_sus_versiones_vigentes(
    con_un_responsable: TestClient,
) -> None:
    # Arrange: la versión vieja traía su CC-2600, y la que la reemplazó ya no
    empleados = _base_con(con_un_responsable, "Empleados", ["CC-1600", "CC-2600"])
    _version_de_enero(con_un_responsable, empleados, ["CC-1600"])
    _crear_regla(con_un_responsable, _regla(fijos=[], pedazos=[_por_base(empleados, True, [])]))
    # Act
    reglas = _reglas(con_un_responsable, usuario=RESPONSABLE).json()
    # Assert: la base ya no le reparte (decisión 93)
    assert reglas == []


def test_listar_reglas_quien_tiene_todas_las_areas_las_ve_todas(
    con_un_responsable: TestClient,
) -> None:
    # Arrange
    _una_que_le_reparte_y_otra_no(con_un_responsable, LE_REPARTE["por un pedazo entero"](""))
    # Act: el analista no tiene áreas, así que las ve todas (decisión 67)
    reglas = _reglas(con_un_responsable).json()
    # Assert
    assert [regla["mes_desde"] for regla in reglas] == [1, 3]
