"""Las tablas de lo real: las cargas del archivo de cada mes y sus movimientos (68 a 71)."""

import uuid

import pytest
from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, entrar_como_la_api

USUARIO = uuid.UUID("00000000-0000-0000-0000-0000000000f1")
CARGA_A = uuid.UUID("00000000-0000-0000-0000-0000000000a4")
CARGA_B = uuid.UUID("00000000-0000-0000-0000-0000000000b4")
IDS = {"a": EMPRESA_A, "b": EMPRESA_B, "usuario": USUARIO, "carga_a": CARGA_A, "carga_b": CARGA_B}
INSERTAR_CARGA = (
    "INSERT INTO cargas (empresa_id, ejercicio_id, mes, archivo, subido_por) "
    "SELECT :a, id, :mes, 'enero-bis.csv', :usuario FROM ejercicios WHERE empresa_id = :a"
)
INSERTAR_MOVIMIENTO = (
    "INSERT INTO movimientos_reales (empresa_id, carga_id, fila, comprobante, fecha, "
    "descripcion, cuenta, centro, debe, haber, monto) "
    "VALUES (:a, :carga_a, :fila, 'PD-7', '2027-01-20', 'Factura', :cuenta, :centro, "
    ":debe, :haber, :monto)"
)
MOVIMIENTO_VALIDO = {
    **IDS, "fila": 3, "cuenta": "5204", "centro": "CC-01", "debe": 500, "haber": 0, "monto": 500,
}


def _sembrar_lo_real(conexion: Connection) -> None:
    """Cada empresa con su 2027, un centro, la carga vigente de enero y un movimiento."""
    sentencias = (
        "INSERT INTO usuarios (id, email, hash_password) VALUES (:usuario, 'u@ejemplo.edu', 'x')",
        "INSERT INTO areas (empresa_id, codigo, nombre) VALUES (:a, 'TI', 'TI'), (:b, 'TI', 'TI')",
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) "
        "SELECT empresa_id, 'CC-01', 'Sistemas', 'ESPECIFICO', id FROM areas",
        "INSERT INTO ejercicios (empresa_id, anio) VALUES (:a, 2027), (:b, 2027)",
        "INSERT INTO cargas (id, empresa_id, ejercicio_id, mes, archivo, subido_por) "
        "SELECT CASE empresa_id WHEN :a THEN CAST(:carga_a AS uuid) "
        "ELSE CAST(:carga_b AS uuid) END, empresa_id, id, 1, 'enero.csv', :usuario FROM ejercicios",
        "INSERT INTO movimientos_reales (empresa_id, carga_id, fila, comprobante, fecha, "
        "descripcion, cuenta, centro, debe, haber, monto) VALUES "
        "(:a, :carga_a, 2, 'PD-1', '2027-01-05', 'Nube', '5204', 'CC-01', 100, 0, 100), "
        "(:b, :carga_b, 2, 'PD-1', '2027-01-05', 'Venta', '4101', 'CC-01', 0, 900, 900)",
    )
    for sentencia in sentencias:
        conexion.execute(text(sentencia), IDS)


@pytest.fixture
def con_lo_real(conexion: Connection) -> Connection:
    _sembrar_lo_real(conexion)
    return conexion


def test_carga_vigente_repetida_en_el_mismo_mes_lanza_error(con_lo_real: Connection) -> None:
    # Arrange: enero ya tiene su carga vigente (decisión 69)
    # Act / Assert
    with pytest.raises(IntegrityError, match="ux_cargas_vigente"):
        con_lo_real.execute(text(INSERTAR_CARGA), {**IDS, "mes": 1})


def test_carga_nueva_con_la_anterior_reemplazada_queda_vigente_y_la_vieja_en_el_historial(
    con_lo_real: Connection,
) -> None:
    # Arrange
    con_lo_real.execute(text("UPDATE cargas SET reemplazada_en = now() WHERE id = :carga_a"), IDS)
    # Act
    con_lo_real.execute(text(INSERTAR_CARGA), {**IDS, "mes": 1})
    # Assert
    filas = con_lo_real.execute(
        text("SELECT archivo, reemplazada_en IS NULL FROM cargas WHERE empresa_id = :a "
             "ORDER BY archivo"),
        IDS,
    ).all()
    assert [tuple(fila) for fila in filas] == [("enero-bis.csv", True), ("enero.csv", False)]


@pytest.mark.parametrize("mes", [0, 13])
def test_carga_de_un_mes_fuera_de_1_a_12_lanza_error(con_lo_real: Connection, mes: int) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_cargas_mes"):
        con_lo_real.execute(text(INSERTAR_CARGA), {**IDS, "mes": mes})


@pytest.mark.parametrize(
    ("debe", "haber", "monto"),
    [(500, 0, 500), (500, 0, -500), (0, 500, 500), (0, 500, -500), ("0.01", 0, "0.01")],
)
def test_movimiento_con_el_monto_que_cuadra_con_debe_y_haber_se_guarda(
    con_lo_real: Connection, debe: object, haber: object, monto: object
) -> None:
    # Act: el signo lo pone el saldo natural de la cuenta (decisión 71)
    valores = {**MOVIMIENTO_VALIDO, "debe": debe, "haber": haber, "monto": monto}
    con_lo_real.execute(text(INSERTAR_MOVIMIENTO), valores)
    # Assert
    guardado = con_lo_real.scalar(text("SELECT monto FROM movimientos_reales WHERE fila = 3"))
    assert str(guardado) == f"{float(monto):.2f}"


@pytest.mark.parametrize(("debe", "haber", "monto"), [(500, 0, 400), (500, 100, 500)])
def test_movimiento_con_el_monto_que_no_cuadra_lanza_error(
    con_lo_real: Connection, debe: int, haber: int, monto: int
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_movimientos_reales_monto"):
        con_lo_real.execute(
            text(INSERTAR_MOVIMIENTO),
            {**MOVIMIENTO_VALIDO, "debe": debe, "haber": haber, "monto": monto},
        )


def test_movimiento_con_debe_negativo_lanza_error(con_lo_real: Connection) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_movimientos_reales_debe_y_haber"):
        con_lo_real.execute(
            text(INSERTAR_MOVIMIENTO), {**MOVIMIENTO_VALIDO, "debe": -500, "monto": -500}
        )


@pytest.mark.parametrize(
    ("cambio", "llave"),
    [
        ({"cuenta": "4101"}, "movimientos_reales_empresa_id_cuenta_fkey"),
        ({"centro": "CC-99"}, "movimientos_reales_empresa_id_centro_fkey"),
    ],
)
def test_movimiento_con_cuenta_de_otra_empresa_o_centro_que_no_existe_lanza_error(
    con_lo_real: Connection, cambio: dict[str, str], llave: str
) -> None:
    # Arrange: 4101 es de la empresa B, no de A (decisión 70)
    # Act / Assert
    with pytest.raises(IntegrityError, match=llave):
        con_lo_real.execute(text(INSERTAR_MOVIMIENTO), {**MOVIMIENTO_VALIDO, **cambio})


def test_movimiento_con_la_fila_repetida_en_su_carga_lanza_error(con_lo_real: Connection) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="movimientos_reales_carga_id_fila_key"):
        con_lo_real.execute(text(INSERTAR_MOVIMIENTO), {**MOVIMIENTO_VALIDO, "fila": 2})


@pytest.mark.parametrize("tabla", ["cargas", "movimientos_reales"])
def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_su_real(
    con_lo_real: Connection, tabla: str
) -> None:
    # Arrange
    entrar_como_la_api(con_lo_real, EMPRESA_A)
    # Act
    empresas = list(con_lo_real.scalars(text(f"SELECT empresa_id FROM {tabla}")))
    # Assert
    assert empresas == [EMPRESA_A]
