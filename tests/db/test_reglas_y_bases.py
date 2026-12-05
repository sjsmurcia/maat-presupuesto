"""Las tablas de las reglas de distribución y de las bases (42 a 44, 78 a 83)."""

import uuid
from typing import Any

import pytest
from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, entrar_como_la_api

USUARIO = uuid.UUID("00000000-0000-0000-0000-0000000000f1")
TABLAS = (
    "bases", "bases_vigencias", "bases_valores",
    "reglas", "reglas_fijos", "reglas_pedazos", "reglas_destinos",
)


def _ids(empresa: uuid.UUID, letra: str, cuenta: str) -> dict[str, Any]:
    def id_(numero: int) -> uuid.UUID:
        return uuid.UUID(f"00000000-0000-0000-0000-0000000{letra}{numero:04d}")

    return {
        "e": empresa, "usuario": USUARIO, "cuenta": cuenta, "regla": id_(1), "base": id_(2),
        "vigencia": id_(3), "pedazo_entero": id_(4), "pedazo_por_base": id_(5),
    }


IDS_A = _ids(EMPRESA_A, "a", "5204")
IDS_B = _ids(EMPRESA_B, "b", "4101")
SIEMBRA_POR_EMPRESA = (
    "INSERT INTO areas (empresa_id, codigo, nombre) VALUES (:e, 'TI', 'TI')",
    "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) "
    "SELECT :e, c.codigo, c.codigo, c.tipo, a.id FROM areas a, (VALUES ('GEN-01', 'GENERICO'), "
    "('CC-01', 'ESPECIFICO'), ('CC-02', 'ESPECIFICO')) AS c (codigo, tipo) WHERE a.empresa_id = :e",
    "INSERT INTO ejercicios (empresa_id, anio) VALUES (:e, 2027)",
    "INSERT INTO bases (id, empresa_id, nombre) VALUES (:base, :e, 'Empleados')",
    "INSERT INTO bases_vigencias (id, empresa_id, base_id, ejercicio_id, mes_desde, creada_por) "
    "SELECT :vigencia, :e, :base, id, 1, :usuario FROM ejercicios WHERE empresa_id = :e",
    "INSERT INTO bases_valores (vigencia_id, centro, empresa_id, valor) "
    "VALUES (:vigencia, 'CC-01', :e, 10), (:vigencia, 'CC-02', :e, 5)",
    "INSERT INTO reglas (id, empresa_id, ejercicio_id, generico, cuenta, mes_desde, creada_por) "
    "SELECT :regla, :e, id, 'GEN-01', :cuenta, 1, :usuario FROM ejercicios WHERE empresa_id = :e",
    "INSERT INTO reglas_fijos (regla_id, centro, empresa_id, monto) "
    "VALUES (:regla, 'CC-01', :e, 500)",
    "INSERT INTO reglas_pedazos (id, empresa_id, regla_id, orden, porcentaje, centro) "
    "VALUES (:pedazo_entero, :e, :regla, 1, 50, 'CC-02')",
    "INSERT INTO reglas_pedazos (id, empresa_id, regla_id, orden, porcentaje, base_id, "
    "toda_la_base) VALUES (:pedazo_por_base, :e, :regla, 2, 50, :base, false)",
    "INSERT INTO reglas_destinos (pedazo_id, centro, empresa_id) "
    "VALUES (:pedazo_por_base, 'CC-01', :e)",
)
INSERTAR_REGLA = (
    "INSERT INTO reglas (empresa_id, ejercicio_id, generico, cuenta, mes_desde, creada_por) "
    "SELECT :e, id, :generico, :cuenta, :mes_desde, :usuario FROM ejercicios WHERE empresa_id = :e"
)
REGLA_NUEVA = {**IDS_A, "generico": "GEN-01", "mes_desde": 1}
INSERTAR_PEDAZO = (
    "INSERT INTO reglas_pedazos (empresa_id, regla_id, orden, porcentaje, centro, base_id, "
    "toda_la_base) VALUES (:e, :regla, :orden, :porcentaje, :centro, :base_id, :toda_la_base)"
)
PEDAZO_NUEVO = {
    **IDS_A, "orden": 3, "porcentaje": 10, "centro": "CC-01", "base_id": None, "toda_la_base": None,
}
INSERTAR_VIGENCIA = (
    "INSERT INTO bases_vigencias (empresa_id, base_id, ejercicio_id, mes_desde, creada_por) "
    "SELECT :e, :base, id, :mes_desde, :usuario FROM ejercicios WHERE empresa_id = :e"
)


@pytest.fixture
def con_reglas(conexion: Connection) -> Connection:
    """Cada empresa con su 2027, la base Empleados y la regla de GEN-01 con sus dos tramos."""
    conexion.execute(
        text("INSERT INTO usuarios (id, email, hash_password) VALUES (:u, 'u@ejemplo.edu', 'x')"),
        {"u": USUARIO},
    )
    for ids in (IDS_A, IDS_B):
        for sentencia in SIEMBRA_POR_EMPRESA:
            conexion.execute(text(sentencia), ids)
    return conexion


def test_regla_vigente_repetida_con_el_mismo_mes_desde_lanza_error(con_reglas: Connection) -> None:
    # Arrange: GEN-01 con la 5204 ya tiene su versión vigente desde enero (decisión 79)
    # Act / Assert
    with pytest.raises(IntegrityError, match="ux_reglas_vigente"):
        con_reglas.execute(text(INSERTAR_REGLA), REGLA_NUEVA)


def test_regla_nueva_con_la_anterior_reemplazada_queda_vigente_y_la_vieja_en_el_historial(
    con_reglas: Connection,
) -> None:
    # Arrange
    con_reglas.execute(text("UPDATE reglas SET reemplazada_en = now() WHERE id = :regla"), IDS_A)
    # Act
    con_reglas.execute(text(INSERTAR_REGLA), REGLA_NUEVA)
    # Assert
    filas = con_reglas.execute(
        text("SELECT id = :regla, reemplazada_en IS NULL FROM reglas WHERE empresa_id = :e"),
        IDS_A,
    ).all()
    assert sorted(tuple(fila) for fila in filas) == [(False, True), (True, False)]


def test_regla_desde_julio_convive_con_la_de_enero(con_reglas: Connection) -> None:
    # Act: la de enero sigue valiendo de enero a junio (decisión 16)
    con_reglas.execute(text(INSERTAR_REGLA), {**REGLA_NUEVA, "mes_desde": 7})
    # Assert
    meses = con_reglas.scalars(
        text("SELECT mes_desde FROM reglas WHERE empresa_id = :e AND reemplazada_en IS NULL "
             "ORDER BY mes_desde"),
        IDS_A,
    ).all()
    assert meses == [1, 7]


@pytest.mark.parametrize("mes_desde", [0, 13])
def test_regla_con_mes_desde_fuera_de_1_a_12_lanza_error(
    con_reglas: Connection, mes_desde: int
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_reglas_mes_desde"):
        con_reglas.execute(text(INSERTAR_REGLA), {**REGLA_NUEVA, "mes_desde": mes_desde})


@pytest.mark.parametrize(
    ("cambio", "llave"),
    [
        ({"generico": "GEN-99"}, "reglas_empresa_id_generico_fkey"),
        ({"cuenta": "4101"}, "reglas_empresa_id_cuenta_fkey"),
    ],
)
def test_regla_con_un_centro_que_no_existe_o_una_cuenta_de_otra_empresa_lanza_error(
    con_reglas: Connection, cambio: dict[str, str], llave: str
) -> None:
    # Arrange: 4101 es de la empresa B, no de A
    # Act / Assert
    with pytest.raises(IntegrityError, match=llave):
        con_reglas.execute(text(INSERTAR_REGLA), {**REGLA_NUEVA, "mes_desde": 7, **cambio})


@pytest.mark.parametrize("monto", [0, -500])
def test_fijo_con_monto_cero_o_negativo_lanza_error(con_reglas: Connection, monto: int) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_reglas_fijos_monto"):
        con_reglas.execute(
            text("INSERT INTO reglas_fijos (regla_id, centro, empresa_id, monto) "
                 "VALUES (:regla, 'CC-02', :e, :monto)"),
            {**IDS_A, "monto": monto},
        )


def test_fijo_repetido_para_el_mismo_centro_de_la_regla_lanza_error(
    con_reglas: Connection,
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="reglas_fijos_pkey"):
        con_reglas.execute(
            text("INSERT INTO reglas_fijos (regla_id, centro, empresa_id, monto) "
                 "VALUES (:regla, 'CC-01', :e, 100)"),
            IDS_A,
        )


@pytest.mark.parametrize(
    "destino",
    [
        {"centro": "CC-01", "base_id": None, "toda_la_base": None},
        {"centro": None, "base_id": IDS_A["base"], "toda_la_base": True},
        {"centro": None, "base_id": IDS_A["base"], "toda_la_base": False},
    ],
)
def test_pedazo_entero_a_un_centro_o_por_una_base_se_guarda(
    con_reglas: Connection, destino: dict[str, Any]
) -> None:
    # Act (decisiones 43 y 80)
    con_reglas.execute(text(INSERTAR_PEDAZO), {**PEDAZO_NUEVO, **destino})
    # Assert
    guardados = con_reglas.scalar(
        text("SELECT count(*) FROM reglas_pedazos WHERE regla_id = :regla"), IDS_A
    )
    assert guardados == 3


@pytest.mark.parametrize(
    "destino",
    [
        {"centro": "CC-01", "base_id": IDS_A["base"], "toda_la_base": True},
        {"centro": None, "base_id": None, "toda_la_base": None},
        {"centro": "CC-01", "base_id": None, "toda_la_base": True},
        {"centro": None, "base_id": IDS_A["base"], "toda_la_base": None},
    ],
)
def test_pedazo_sin_un_solo_destino_claro_lanza_error(
    con_reglas: Connection, destino: dict[str, Any]
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_reglas_pedazos_destino"):
        con_reglas.execute(text(INSERTAR_PEDAZO), {**PEDAZO_NUEVO, **destino})


@pytest.mark.parametrize("porcentaje", [0, -5, "100.01"])
def test_pedazo_con_porcentaje_fuera_de_0_a_100_lanza_error(
    con_reglas: Connection, porcentaje: object
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_reglas_pedazos_porcentaje"):
        con_reglas.execute(text(INSERTAR_PEDAZO), {**PEDAZO_NUEVO, "porcentaje": porcentaje})


def test_pedazo_con_porcentaje_de_muchos_decimales_se_guarda_exacto(
    con_reglas: Connection,
) -> None:
    # Act: los porcentajes llevan los decimales que necesiten (regla de oro 1)
    con_reglas.execute(text(INSERTAR_PEDAZO), {**PEDAZO_NUEVO, "porcentaje": "33.3333333333"})
    # Assert
    guardado = con_reglas.scalar(
        text("SELECT porcentaje FROM reglas_pedazos WHERE regla_id = :regla AND orden = 3"), IDS_A
    )
    assert str(guardado) == "33.3333333333"


def test_pedazo_con_el_orden_repetido_en_su_regla_lanza_error(con_reglas: Connection) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="reglas_pedazos_regla_id_orden_key"):
        con_reglas.execute(text(INSERTAR_PEDAZO), {**PEDAZO_NUEVO, "orden": 1})


def test_pedazo_con_la_base_de_otra_empresa_lanza_error(con_reglas: Connection) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="reglas_pedazos_empresa_id_base_id_fkey"):
        con_reglas.execute(
            text(INSERTAR_PEDAZO),
            {**PEDAZO_NUEVO, "centro": None, "base_id": IDS_B["base"], "toda_la_base": True},
        )


@pytest.mark.parametrize(
    ("nombre", "error"), [("Empleados", "bases_empresa_id_nombre_key"), ("  ", "ck_bases_nombre")]
)
def test_base_con_nombre_repetido_o_vacio_lanza_error(
    con_reglas: Connection, nombre: str, error: str
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match=error):
        con_reglas.execute(
            text("INSERT INTO bases (empresa_id, nombre) VALUES (:e, :nombre)"),
            {**IDS_A, "nombre": nombre},
        )


def test_vigencia_de_base_repetida_con_el_mismo_mes_desde_lanza_error(
    con_reglas: Connection,
) -> None:
    # Act / Assert: una corrección es una versión nueva y la anterior queda reemplazada (79)
    with pytest.raises(IntegrityError, match="ux_bases_vigencias_vigente"):
        con_reglas.execute(text(INSERTAR_VIGENCIA), {**IDS_A, "mes_desde": 1})


def test_valor_de_base_negativo_lanza_error(con_reglas: Connection) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_bases_valores_valor"):
        con_reglas.execute(
            text("INSERT INTO bases_valores (vigencia_id, centro, empresa_id, valor) "
                 "VALUES (:vigencia, 'GEN-01', :e, -1)"),
            IDS_A,
        )


@pytest.mark.parametrize("tabla", TABLAS)
def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_sus_reglas_y_bases(
    con_reglas: Connection, tabla: str
) -> None:
    # Arrange
    entrar_como_la_api(con_reglas, EMPRESA_A)
    # Act
    empresas = set(con_reglas.scalars(text(f"SELECT empresa_id FROM {tabla}")))
    # Assert
    assert empresas == {EMPRESA_A}


@pytest.mark.parametrize("tabla", TABLAS)
def test_rls_de_las_reglas_y_bases_esta_activo_y_forzado(conexion: Connection, tabla: str) -> None:
    # Act: forzado, para que ni el dueño de la tabla se salte la separación por empresa
    rls = conexion.execute(
        text("SELECT relrowsecurity, relforcerowsecurity FROM pg_class WHERE relname = :tabla"),
        {"tabla": tabla},
    ).one()
    # Assert
    assert tuple(rls) == (True, True)
