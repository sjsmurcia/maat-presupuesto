"""Las bases de reparto y sus versiones (decisiones 44, 79, 81, 83, 84, 86, 87, 89 y 93)."""

import uuid
from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from backend.bases import NO_RECIBE
from backend.errores import DATOS_INVALIDOS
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
)


@pytest.fixture
def con_centros(cliente: TestClient, motor: Engine) -> Iterator[TestClient]:
    """Un centro de cada clase en la empresa C y los ejercicios 2026 y 2027."""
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
        motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:c, 2026), (:c, 2027)",
        c=EMPRESA_C,
    )
    yield cliente


def _crear_base(cliente: TestClient, nombre: str, usuario: uuid.UUID = ANALISTA) -> Response:
    return cliente.post(
        f"/api/empresas/{EMPRESA_C}/bases", json={"nombre": nombre}, headers=encabezado_de(usuario)
    )


def _crear_vigencia(
    cliente: TestClient, base_id: str, mes_desde: int, valores: list[dict[str, Any]],
    anio: int = 2027,
) -> Response:
    return cliente.post(
        f"/api/empresas/{EMPRESA_C}/ejercicios/{anio}/bases/{base_id}/vigencias",
        json={"mes_desde": mes_desde, "valores": valores}, headers=encabezado_de(ANALISTA),
    )


def _bases(
    cliente: TestClient, usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C
) -> Response:
    return cliente.get(
        f"/api/empresas/{empresa}/bases", params={"anio": 2027}, headers=encabezado_de(usuario)
    )


def _empleados(cliente: TestClient) -> str:
    return _crear_base(cliente, "Empleados").json()["id"]


def _version(motor: Engine, base_id: str, anio: int, valor: str) -> None:
    """Una versión desde enero con un solo valor, armada como dueño de la base."""
    ejecutar_sql(
        motor,
        "WITH v AS (INSERT INTO bases_vigencias"
        " (empresa_id, base_id, ejercicio_id, mes_desde, creada_por)"
        " SELECT :c, :b, id, 1, :a FROM ejercicios WHERE empresa_id = :c AND anio = :anio"
        " RETURNING id)"
        " INSERT INTO bases_valores (vigencia_id, centro, empresa_id, valor)"
        " SELECT id, 'CC-1600', :c, :valor FROM v",
        c=EMPRESA_C, b=base_id, a=ANALISTA, anio=anio, valor=valor,
    )


def test_crear_base_responde_201_con_su_nombre(con_centros: TestClient) -> None:
    # Act
    respuesta = _crear_base(con_centros, "  Empleados ")
    # Assert
    assert respuesta.status_code == 201
    assert respuesta.json()["nombre"] == "Empleados"


def test_crear_base_con_un_nombre_repetido_devuelve_409(con_centros: TestClient) -> None:
    # Arrange
    _crear_base(con_centros, "Empleados")
    # Act
    respuesta = _crear_base(con_centros, "Empleados")
    # Assert
    mensaje = "Ya hay una base «Empleados» en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (409, {"mensaje": mensaje})


def test_crear_vigencia_guarda_sus_valores_con_quien_la_creo(con_centros: TestClient) -> None:
    # Arrange: un específico y un institucional, que son los que reciben (decisión 81)
    base_id = _empleados(con_centros)
    valores = [{"destino": "CC-1600", "valor": "12"}, {"destino": "CC-1700", "valor": "3.5"}]
    # Act
    respuesta = _crear_vigencia(con_centros, base_id, 3, valores)
    # Assert
    vigencia = respuesta.json()
    assert respuesta.status_code == 201
    assert (vigencia["mes_desde"], vigencia["creada_por"], vigencia["reemplazada_en"]) == (
        3, "analista@ejemplo.edu", None,
    )
    assert vigencia["valores"] == valores


def test_crear_vigencia_del_mismo_mes_deja_la_anterior_como_reemplazada(
    con_centros: TestClient,
) -> None:
    # Arrange
    base_id = _empleados(con_centros)
    _crear_vigencia(con_centros, base_id, 3, [{"destino": "CC-1600", "valor": "12"}])
    # Act
    _crear_vigencia(con_centros, base_id, 3, [{"destino": "CC-1600", "valor": "15"}])
    # Assert: la nueva primero, y la anterior se sigue viendo con sus valores (decisión 79)
    versiones = _bases(con_centros).json()[0]["versiones"]
    assert [(v["valores"][0]["valor"], v["reemplazada_en"] is None) for v in versiones] == [
        ("15", True), ("12", False),
    ]


def test_crear_vigencia_de_un_mes_anterior_no_toca_las_siguientes(
    con_centros: TestClient,
) -> None:
    # Arrange
    base_id = _empleados(con_centros)
    _crear_vigencia(con_centros, base_id, 9, [{"destino": "CC-1600", "valor": "12"}])
    # Act
    _crear_vigencia(con_centros, base_id, 7, [{"destino": "CC-1600", "valor": "10"}])
    # Assert: la de julio vale hasta agosto, y la de septiembre sigue (decisión 84)
    versiones = _bases(con_centros).json()[0]["versiones"]
    assert [(v["mes_desde"], v["reemplazada_en"]) for v in versiones] == [(7, None), (9, None)]


@pytest.mark.parametrize(
    ("valores", "mensaje"),
    [
        ([], "La base necesita al menos un valor"),
        ([{"destino": "CC-9999", "valor": "1"}], "El centro CC-9999 no existe o está inactivo"),
        ([{"destino": "CC-1800", "valor": "1"}], "El centro CC-1800 no existe o está inactivo"),
        (
            [{"destino": "CC-1900", "valor": "1"}],
            f"El centro CC-1900 {NO_RECIBE}",
        ),
        ([{"destino": "CC-1600", "valor": "-1"}], "El valor de CC-1600 no puede ser negativo"),
        (
            [{"destino": "CC-1600", "valor": "1"}, {"destino": "CC-1600", "valor": "2"}],
            "El destino CC-1600 está repetido",
        ),
        # al cierre no habría con qué repartir (decisión 89)
        (
            [{"destino": "CC-1600", "valor": "0"}, {"destino": "CC-1700", "valor": "0.00"}],
            "Los valores de la base no pueden ser todos cero",
        ),
    ],
)
def test_crear_vigencia_con_un_valor_que_no_entra_devuelve_422(
    con_centros: TestClient, valores: list[dict[str, Any]], mensaje: str
) -> None:
    # Arrange
    base_id = _empleados(con_centros)
    # Act
    respuesta = _crear_vigencia(con_centros, base_id, 1, valores)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


UNA_VERSION_NUEVA = "una versión nueva vale desde el mes abierto"


@pytest.mark.parametrize(
    ("cerrados", "mes_desde", "codigo", "mensaje"),
    [
        (3, 1, 422, f"El mes 1 ya está cerrado: {UNA_VERSION_NUEVA} (4)"),
        (3, 3, 422, f"El mes 3 ya está cerrado: {UNA_VERSION_NUEVA} (4)"),
        (
            12, 12, 409,
            "El ejercicio 2027 tiene los 12 meses cerrados: ya no recibe versiones nuevas",
        ),
    ],
)
def test_crear_vigencia_desde_un_mes_cerrado_devuelve_su_error(
    con_centros: TestClient, motor: Engine, cerrados: int, mes_desde: int, codigo: int,
    mensaje: str,
) -> None:
    # Arrange: un mes cerrado ya tiene su foto (decisiones 21 y 46)
    cerrar_hasta(motor, cerrados)
    valores = [{"destino": "CC-1600", "valor": "1"}]
    # Act
    respuesta = _crear_vigencia(con_centros, _empleados(con_centros), mes_desde, valores)
    # Assert: una versión vale desde un mes abierto (decisión 79)
    assert (respuesta.status_code, respuesta.json()) == (codigo, {"mensaje": mensaje})


def test_crear_vigencia_desde_el_mes_abierto_responde_201(
    con_centros: TestClient, motor: Engine
) -> None:
    # Arrange
    cerrar_hasta(motor, 3)
    # Act
    respuesta = _crear_vigencia(
        con_centros, _empleados(con_centros), 4, [{"destino": "CC-1600", "valor": "1"}]
    )
    # Assert
    assert respuesta.status_code == 201


def test_crear_vigencia_de_un_mes_que_no_existe_devuelve_422(con_centros: TestClient) -> None:
    # Act
    respuesta = _crear_vigencia(con_centros, _empleados(con_centros), 13, [])
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": DATOS_INVALIDOS})


def test_crear_vigencia_de_una_base_que_no_existe_devuelve_404(con_centros: TestClient) -> None:
    # Arrange
    base_id = uuid.UUID(int=1)
    # Act
    respuesta = _crear_vigencia(con_centros, str(base_id), 1, [])
    # Assert
    mensaje = f"No existe la base {base_id}"
    assert (respuesta.status_code, respuesta.json()) == (404, {"mensaje": mensaje})


def test_listar_bases_trae_las_versiones_del_ejercicio(
    con_centros: TestClient, motor: Engine
) -> None:
    # Arrange: una base con una versión de 2026 y otra de 2027, y una base sin versiones
    base_id = _empleados(con_centros)
    _crear_base(con_centros, "Metros cuadrados")
    _version(motor, base_id, 2026, "8")
    _version(motor, base_id, 2027, "9")
    # Act
    bases = _bases(con_centros).json()
    # Assert
    assert [(base["nombre"], len(base["versiones"])) for base in bases] == [
        ("Empleados", 1), ("Metros cuadrados", 0),
    ]
    version = bases[0]["versiones"][0]
    assert (version["mes_desde"], version["creada_por"], version["reemplazada_en"]) == (
        1, "analista@ejemplo.edu", None,
    )
    assert version["valores"] == [{"destino": "CC-1600", "valor": "9"}]


def test_listar_bases_lo_puede_quien_ve_el_tablero(cliente: TestClient, motor: Engine) -> None:
    # Arrange: el responsable tiene tablero.ver, pero no reglas.editar (decisión 87)
    ejecutar_sql(motor, "INSERT INTO ejercicios (empresa_id, anio) VALUES (:d, 2027)", d=EMPRESA_D)
    # Act
    respuesta = _bases(cliente, usuario=RESPONSABLE, empresa=EMPRESA_D)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (200, [])


@pytest.fixture
def con_un_responsable(con_centros: TestClient, motor: Engine) -> TestClient:
    sembrar_un_responsable_en_c(motor)
    return con_centros


def _una_con_sus_centros_y_dos_sin_ellos(cliente: TestClient) -> None:
    """El CC-2600 del responsable tiene valor solo en Empleados; Vehículos no tiene versiones."""
    _crear_vigencia(
        cliente, _empleados(cliente), 1,
        [{"destino": "CC-1600", "valor": "12"}, {"destino": "CC-2600", "valor": "3"}],
    )
    metros = _crear_base(cliente, "Metros cuadrados").json()["id"]
    _crear_vigencia(cliente, metros, 1, [{"destino": "CC-1600", "valor": "40"}])
    _crear_base(cliente, "Vehículos")


def test_listar_bases_al_responsable_le_muestra_las_de_sus_centros_completas(
    con_un_responsable: TestClient,
) -> None:
    # Arrange
    _una_con_sus_centros_y_dos_sin_ellos(con_un_responsable)
    # Act
    bases = _bases(con_un_responsable, usuario=RESPONSABLE).json()
    # Assert: con los valores de todos los centros (decisión 87)
    valores = [{"destino": "CC-1600", "valor": "12"}, {"destino": "CC-2600", "valor": "3"}]
    assert [(base["nombre"], [v["valores"] for v in base["versiones"]]) for base in bases] == [
        ("Empleados", [valores]),
    ]


def test_listar_bases_al_responsable_no_le_muestra_la_que_ya_no_tiene_sus_centros(
    con_un_responsable: TestClient,
) -> None:
    # Arrange: la versión vieja traía su CC-2600, y la que la reemplazó ya no
    base_id = _empleados(con_un_responsable)
    _crear_vigencia(con_un_responsable, base_id, 1, [{"destino": "CC-2600", "valor": "3"}])
    _crear_vigencia(con_un_responsable, base_id, 1, [{"destino": "CC-1600", "valor": "12"}])
    # Act
    bases = _bases(con_un_responsable, usuario=RESPONSABLE).json()
    # Assert: se mira solo lo vigente (decisión 93)
    assert bases == []


def test_listar_bases_quien_tiene_todas_las_areas_las_ve_todas(
    con_un_responsable: TestClient,
) -> None:
    # Arrange
    _una_con_sus_centros_y_dos_sin_ellos(con_un_responsable)
    # Act: el analista no tiene áreas, así que las ve todas (decisión 67)
    bases = _bases(con_un_responsable).json()
    # Assert
    assert [base["nombre"] for base in bases] == ["Empleados", "Metros cuadrados", "Vehículos"]


def test_crear_base_sin_reglas_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable no edita las bases (decisión 83)
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/bases", json={"nombre": "Empleados"},
        headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    mensaje = "Te falta el permiso reglas.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def test_crear_vigencia_sin_reglas_editar_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/ejercicios/2027/bases/{uuid.UUID(int=1)}/vigencias",
        json={"mes_desde": 1, "valores": []}, headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    mensaje = "Te falta el permiso reglas.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})


def _subir_la_base(
    cliente: TestClient, base_id: str, ruta: str, contenido: bytes, nombre: str = "base.csv",
    usuario: uuid.UUID = ANALISTA, empresa: uuid.UUID = EMPRESA_C,
) -> Response:
    return cliente.post(
        f"/api/empresas/{empresa}/ejercicios/2027/bases/{base_id}/vigencias{ruta}",
        data={"mes_desde": "4"}, files={"archivo": (nombre, contenido, "text/csv")},
        headers=encabezado_de(usuario),
    )


def test_vista_previa_de_la_base_muestra_los_valores_sin_guardar_nada(
    con_centros: TestClient,
) -> None:
    # Arrange
    base_id = _empleados(con_centros)
    # Act
    respuesta = _subir_la_base(
        con_centros, base_id, "/vista-previa", b"destino,valor\nCC-1700,2\nCC-1600,12\n"
    )
    # Assert
    valores = [{"destino": "CC-1600", "valor": "12"}, {"destino": "CC-1700", "valor": "2"}]
    assert respuesta.json() == {"valores": valores, "errores": []}
    assert _bases(con_centros).json()[0]["versiones"] == []


def test_vista_previa_de_la_base_junta_los_errores_de_las_celdas_y_los_destinos(
    con_centros: TestClient,
) -> None:
    # Arrange: un valor que no se lee, un genérico y un destino repetido
    contenido = b"destino,valor\nCC-1600,doce\nCC-1900,1\nCC-1700,2\nCC-1700,3\n"
    # Act
    vista = _subir_la_base(con_centros, _empleados(con_centros), "/vista-previa", contenido).json()
    # Assert: todos los errores, en el orden de las filas (decisión 40)
    assert vista["errores"] == [
        {"fila": 2, "mensaje": "El valor «doce» no es un número"},
        {"fila": 3, "mensaje": f"El centro CC-1900 {NO_RECIBE}"},
        {"fila": 5, "mensaje": "El destino CC-1700 está repetido"},
    ]


def test_cargar_la_base_crea_la_version_desde_el_mes_del_formulario(
    con_centros: TestClient,
) -> None:
    # Act
    respuesta = _subir_la_base(
        con_centros, _empleados(con_centros), "/archivo", b"destino,valor\nCC-1600,12\n"
    )
    # Assert
    version = respuesta.json()
    assert respuesta.status_code == 201
    assert (version["mes_desde"], version["valores"]) == (
        4, [{"destino": "CC-1600", "valor": "12"}],
    )


def test_cargar_la_base_con_un_error_devuelve_422_y_no_guarda_nada(
    con_centros: TestClient,
) -> None:
    # Arrange
    base_id = _empleados(con_centros)
    # Act: entra entera o no entra (decisión 44)
    respuesta = _subir_la_base(
        con_centros, base_id, "/archivo", b"destino,valor\nCC-1600,12\nCC-9999,1\n"
    )
    # Assert
    cuerpo = respuesta.json()
    assert respuesta.status_code == 422
    assert cuerpo["mensaje"] == "El archivo tiene 1 fila con error: no se cargó nada"
    assert [error["fila"] for error in cuerpo["errores"]] == [3]
    assert _bases(con_centros).json()[0]["versiones"] == []


@pytest.mark.parametrize(
    ("contenido", "codigo", "mensaje"),
    [
        (b"destino\nCC-1600\n", 422, "Al archivo le faltan las columnas: valor"),
        (b"destino,valor\n", 422, "La base necesita al menos un valor"),
        (
            b"destino,valor\nCC-1600,0\nCC-1700,0\n", 422,
            "Los valores de la base no pueden ser todos cero",  # decisión 89
        ),
        (
            b"x" * (4 * 1024 * 1024 + 1), 413,
            "El archivo pesa más de 4 MB, que es lo máximo que se puede subir",
        ),
    ],
)
def test_cargar_la_base_que_no_se_puede_leer_entera_devuelve_su_error(
    con_centros: TestClient, contenido: bytes, codigo: int, mensaje: str
) -> None:
    # Act
    respuesta = _subir_la_base(con_centros, _empleados(con_centros), "/archivo", contenido)
    # Assert
    assert (respuesta.status_code, respuesta.json()) == (codigo, {"mensaje": mensaje})


def test_cargar_la_base_desde_un_mes_cerrado_devuelve_422(
    con_centros: TestClient, motor: Engine
) -> None:
    # Arrange: el formulario manda abril, que ya está cerrado
    cerrar_hasta(motor, 4)
    # Act
    respuesta = _subir_la_base(
        con_centros, _empleados(con_centros), "/archivo", b"destino,valor\nCC-1600,12\n"
    )
    # Assert
    mensaje = f"El mes 4 ya está cerrado: {UNA_VERSION_NUEVA} (5)"
    assert (respuesta.status_code, respuesta.json()) == (422, {"mensaje": mensaje})


def test_vista_previa_de_la_base_sin_reglas_editar_devuelve_403(cliente: TestClient) -> None:
    # Act
    respuesta = _subir_la_base(
        cliente, str(uuid.UUID(int=1)), "/vista-previa", b"destino,valor\n",
        usuario=RESPONSABLE, empresa=EMPRESA_D,
    )
    # Assert
    mensaje = "Te falta el permiso reglas.editar en esta empresa"
    assert (respuesta.status_code, respuesta.json()) == (403, {"mensaje": mensaje})
