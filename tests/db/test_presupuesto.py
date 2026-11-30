"""Las tablas del presupuesto: ejercicios, líneas de detalle, montos por mes y períodos."""

import uuid

import pytest
from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, entrar_como_la_api

AREA_A = uuid.UUID("00000000-0000-0000-0000-0000000000a1")
AREA_B = uuid.UUID("00000000-0000-0000-0000-0000000000b1")
EJERCICIO_A = uuid.UUID("00000000-0000-0000-0000-0000000000a2")
EJERCICIO_B = uuid.UUID("00000000-0000-0000-0000-0000000000b2")
LINEA_A = uuid.UUID("00000000-0000-0000-0000-0000000000a3")
LINEA_B = uuid.UUID("00000000-0000-0000-0000-0000000000b3")
IDS = {
    "a": EMPRESA_A, "b": EMPRESA_B, "area_a": AREA_A, "area_b": AREA_B,
    "ej_a": EJERCICIO_A, "ej_b": EJERCICIO_B, "linea_a": LINEA_A, "linea_b": LINEA_B,
}
INSERTAR_LINEA = (
    "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id) "
    "VALUES (:a, :ej_a, '5204', 'Licencias de diseño', :area)"
)


def _sembrar_presupuestos(conexion: Connection) -> None:
    """Cada empresa con su ejercicio 2027, un área, una línea, su monto de enero y un período."""
    sentencias = (
        "INSERT INTO areas (id, empresa_id, codigo, nombre) "
        "VALUES (:area_a, :a, 'TI', 'Tecnología'), (:area_b, :b, 'VTA', 'Ventas')",
        "INSERT INTO ejercicios (id, empresa_id, anio) VALUES (:ej_a, :a, 2027), (:ej_b, :b, 2027)",
        "INSERT INTO lineas (id, empresa_id, ejercicio_id, cuenta, descripcion, area_id) VALUES "
        "(:linea_a, :a, :ej_a, '5204', 'Nube', :area_a), "
        "(:linea_b, :b, :ej_b, '4101', 'Ventas de contado', :area_b)",
        "INSERT INTO montos (linea_id, mes, empresa_id, monto) "
        "VALUES (:linea_a, 1, :a, 1000.00), (:linea_b, 1, :b, 5000.00)",
        "INSERT INTO periodos (empresa_id, ejercicio_id, mes_desde, mes_hasta) "
        "VALUES (:a, :ej_a, 1, 12), (:b, :ej_b, 1, 12)",
    )
    for sentencia in sentencias:
        conexion.execute(text(sentencia), IDS)


@pytest.fixture
def con_presupuestos(conexion: Connection) -> Connection:
    _sembrar_presupuestos(conexion)
    return conexion


def test_ejercicio_repetido_en_la_misma_empresa_lanza_error(con_presupuestos: Connection) -> None:
    # Arrange: la empresa A ya tiene su 2027
    insertar = text("INSERT INTO ejercicios (empresa_id, anio) VALUES (:a, 2027)")
    # Act / Assert
    with pytest.raises(IntegrityError, match="ejercicios_empresa_id_anio_key"):
        con_presupuestos.execute(insertar, IDS)


def test_ejercicio_nuevo_queda_en_borrador_y_sin_meses_cerrados(
    con_presupuestos: Connection,
) -> None:
    # Act
    fila = con_presupuestos.execute(
        text("SELECT estado, ultimo_mes_cerrado FROM ejercicios WHERE id = :ej_a"), IDS
    ).one()
    # Assert
    assert tuple(fila) == ("BORRADOR", 0)


@pytest.mark.parametrize(
    ("estado", "aprobado_en"),
    [("APROBADO", None), ("BORRADOR", "2027-01-15T10:00:00Z")],
)
def test_ejercicio_aprobado_sin_fecha_o_con_fecha_sin_aprobar_lanza_error(
    con_presupuestos: Connection, estado: str, aprobado_en: str | None
) -> None:
    # Arrange
    insertar = text(
        "INSERT INTO ejercicios (empresa_id, anio, estado, aprobado_en) "
        "VALUES (:a, 2028, :estado, :aprobado_en)"
    )
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_ejercicios_aprobacion"):
        con_presupuestos.execute(insertar, {**IDS, "estado": estado, "aprobado_en": aprobado_en})


@pytest.mark.parametrize("ultimo_mes_cerrado", [-1, 13])
def test_ejercicio_con_el_ultimo_mes_cerrado_fuera_de_0_a_12_lanza_error(
    con_presupuestos: Connection, ultimo_mes_cerrado: int
) -> None:
    # Arrange
    actualizar = text("UPDATE ejercicios SET ultimo_mes_cerrado = :mes WHERE id = :ej_a")
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_ejercicios_ultimo_mes_cerrado"):
        con_presupuestos.execute(actualizar, {**IDS, "mes": ultimo_mes_cerrado})


def test_linea_repetida_en_el_ejercicio_lanza_error(con_presupuestos: Connection) -> None:
    # Arrange: misma cuenta, descripción y responsable (decisión 35)
    insertar = text(INSERTAR_LINEA.replace("Licencias de diseño", "Nube"))
    # Act / Assert
    with pytest.raises(IntegrityError, match="lineas_ejercicio_id_cuenta_descripcion_area_id_key"):
        con_presupuestos.execute(insertar, {**IDS, "area": AREA_A})


def test_linea_con_el_area_de_otra_empresa_lanza_error(con_presupuestos: Connection) -> None:
    # Act / Assert: el área es de B y la línea es de A
    with pytest.raises(IntegrityError, match="lineas_empresa_id_area_id_fkey"):
        con_presupuestos.execute(text(INSERTAR_LINEA), {**IDS, "area": AREA_B})


def test_linea_con_una_cuenta_que_no_esta_en_el_catalogo_lanza_error(
    con_presupuestos: Connection,
) -> None:
    # Arrange: la 5999 no existe en el catálogo de A
    insertar = text(INSERTAR_LINEA.replace("'5204'", "'5999'"))
    # Act / Assert
    with pytest.raises(IntegrityError, match="lineas_empresa_id_cuenta_fkey"):
        con_presupuestos.execute(insertar, {**IDS, "area": AREA_A})


@pytest.mark.parametrize("mes", [0, 13])
def test_monto_de_un_mes_fuera_de_1_a_12_lanza_error(
    con_presupuestos: Connection, mes: int
) -> None:
    # Arrange
    insertar = text(
        "INSERT INTO montos (linea_id, mes, empresa_id, monto) VALUES (:linea_a, :mes, :a, 1.00)"
    )
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_montos_mes"):
        con_presupuestos.execute(insertar, {**IDS, "mes": mes})


def test_monto_guarda_los_centavos_exactos(con_presupuestos: Connection) -> None:
    # Arrange
    con_presupuestos.execute(
        text(
            "INSERT INTO montos (linea_id, mes, empresa_id, monto) "
            "VALUES (:linea_a, 2, :a, 833.33)"
        ),
        IDS,
    )
    # Act
    monto = con_presupuestos.scalar(
        text("SELECT monto::text FROM montos WHERE linea_id = :linea_a AND mes = 2"), IDS
    )
    # Assert
    assert monto == "833.33"


@pytest.mark.parametrize(("desde", "hasta"), [(0, 3), (5, 4), (10, 13)])
def test_periodo_con_meses_fuera_de_orden_o_de_1_a_12_lanza_error(
    con_presupuestos: Connection, desde: int, hasta: int
) -> None:
    # Arrange
    insertar = text(
        "INSERT INTO periodos (empresa_id, ejercicio_id, mes_desde, mes_hasta) "
        "VALUES (:a, :ej_a, :desde, :hasta)"
    )
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_periodos_meses"):
        con_presupuestos.execute(insertar, {**IDS, "desde": desde, "hasta": hasta})


@pytest.mark.parametrize("tabla", ["ejercicios", "lineas", "montos", "periodos"])
def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_su_presupuesto(
    con_presupuestos: Connection, tabla: str
) -> None:
    # Arrange
    entrar_como_la_api(con_presupuestos, EMPRESA_A)
    # Act
    empresas = list(con_presupuestos.scalars(text(f"SELECT empresa_id FROM {tabla}")))
    # Assert
    assert empresas == [EMPRESA_A]
