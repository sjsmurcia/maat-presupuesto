"""Las tablas de los cierres y de su foto (decisiones 21, 46, 82, 97 y 99)."""

import uuid
from typing import Any

import pytest
from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, entrar_como_la_api

USUARIO = uuid.UUID("00000000-0000-0000-0000-0000000000f1")
TABLAS = ("cierres", "cierres_foto")


def _ids(empresa: uuid.UUID, letra: str, cuenta: str) -> dict[str, Any]:
    return {
        "e": empresa, "usuario": USUARIO, "cuenta": cuenta,
        "area": uuid.UUID(f"00000000-0000-0000-0000-0000000{letra}0001"),
        "cierre": uuid.UUID(f"00000000-0000-0000-0000-0000000{letra}0002"),
    }


IDS_A = _ids(EMPRESA_A, "a", "5204")
IDS_B = _ids(EMPRESA_B, "b", "4101")
INSERTAR_FILA = (
    "INSERT INTO cierres_foto (empresa_id, cierre_id, cuenta, area_id, centro, origen, destino, "
    "motivo, presupuesto, real) VALUES (:e, :cierre, :cuenta, :area, :centro, :origen, :destino, "
    ":motivo, :presupuesto, :real)"
)
# Lo que GEN-01 le repartió a CC-01, y el presupuesto directo del área, que no tiene centro.
REPARTIDA = {"centro": "CC-01", "origen": "GEN-01", "destino": "DISTRIBUIDO", "motivo": None}
DEL_AREA = {"centro": None, "origen": None, "destino": "DIRECTO", "motivo": None}
SIEMBRA_POR_EMPRESA = (
    "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:area, :e, 'TI', 'TI')",
    "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id) "
    "SELECT :e, c.codigo, c.codigo, c.tipo, :area FROM (VALUES ('GEN-01', 'GENERICO'), "
    "('GEN-02', 'GENERICO'), ('CC-01', 'ESPECIFICO')) AS c (codigo, tipo)",
    "INSERT INTO ejercicios (empresa_id, anio) VALUES (:e, 2027)",
    "INSERT INTO cierres (id, empresa_id, ejercicio_id, mes, cerrado_por) "
    "SELECT :cierre, :e, id, 1, :usuario FROM ejercicios WHERE empresa_id = :e",
)


def _fila(ids: dict[str, Any], **cambios: Any) -> dict[str, Any]:
    return {**ids, **REPARTIDA, "presupuesto": 60, "real": 55, **cambios}


@pytest.fixture
def con_cierres(conexion: Connection) -> Connection:
    """Cada empresa con enero de 2027 cerrado, y en su foto un reparto y un presupuesto directo."""
    conexion.execute(
        text("INSERT INTO usuarios (id, email, hash_password) VALUES (:u, 'u@ejemplo.edu', 'x')"),
        {"u": USUARIO},
    )
    for ids in (IDS_A, IDS_B):
        for sentencia in SIEMBRA_POR_EMPRESA:
            conexion.execute(text(sentencia), ids)
        conexion.execute(text(INSERTAR_FILA), _fila(ids))
        conexion.execute(text(INSERTAR_FILA), _fila(ids, **DEL_AREA, presupuesto=100, real=0))
    return conexion


@pytest.mark.parametrize(
    ("mes", "error"),
    [(1, "cierres_ejercicio_id_mes_key"), (0, "ck_cierres_mes"), (13, "ck_cierres_mes")],
)
def test_cierre_repetido_o_de_un_mes_que_no_existe_lanza_error(
    con_cierres: Connection, mes: int, error: str
) -> None:
    # Act / Assert: un mes se cierra una sola vez, y no se reabre (decisión 46)
    with pytest.raises(IntegrityError, match=error):
        con_cierres.execute(
            text("INSERT INTO cierres (empresa_id, ejercicio_id, mes, cerrado_por) "
                 "SELECT :e, id, :mes, :usuario FROM ejercicios WHERE empresa_id = :e"),
            {**IDS_A, "mes": mes},
        )


def test_cierre_guarda_cuando_se_cerro(con_cierres: Connection) -> None:
    # Act
    cerrado_en = con_cierres.scalar(
        text("SELECT cerrado_en FROM cierres WHERE id = :cierre"), IDS_A
    )
    # Assert
    assert cerrado_en is not None


def test_fila_sin_montos_los_guarda_en_cero(con_cierres: Connection) -> None:
    # Act
    con_cierres.execute(
        text("INSERT INTO cierres_foto (empresa_id, cierre_id, cuenta, area_id, centro, origen, "
             "destino) VALUES (:e, :cierre, :cuenta, :area, 'CC-01', 'CC-01', 'DIRECTO')"),
        IDS_A,
    )
    # Assert
    montos = con_cierres.execute(
        text("SELECT presupuesto, real FROM cierres_foto "
             "WHERE empresa_id = :e AND origen = 'CC-01'"),
        IDS_A,
    ).one()
    assert tuple(montos) == (0, 0)


def test_fila_de_un_centro_que_recibe_de_dos_genericos_se_guarda(con_cierres: Connection) -> None:
    # Act: la misma cuenta le llega a CC-01 de GEN-01 y de GEN-02, cada una con su origen
    con_cierres.execute(text(INSERTAR_FILA), _fila(IDS_A, origen="GEN-02"))
    # Assert
    origenes = con_cierres.scalars(
        text("SELECT origen FROM cierres_foto WHERE empresa_id = :e AND centro = 'CC-01' "
             "ORDER BY origen"),
        IDS_A,
    ).all()
    assert origenes == ["GEN-01", "GEN-02"]


@pytest.mark.parametrize("fila", [REPARTIDA, DEL_AREA])
def test_fila_repetida_en_la_foto_lanza_error(
    con_cierres: Connection, fila: dict[str, Any]
) -> None:
    # Act / Assert: sin centro también es la misma fila, para no sumar dos veces
    with pytest.raises(IntegrityError, match="ux_cierres_foto_fila"):
        con_cierres.execute(text(INSERTAR_FILA), _fila(IDS_A, **fila, real=0))


@pytest.mark.parametrize(
    ("cambios", "error"),
    [
        ({"destino": "REPARTIDO"}, "ck_cierres_foto_destino"),
        ({"destino": "CENTRALIZADO", "motivo": "OLVIDO"}, "ck_cierres_foto_motivo"),
        ({"motivo": "SIN_REGLA"}, "ck_cierres_foto_motivo"),
        ({**DEL_AREA, "origen": "GEN-01", "real": 0}, "ck_cierres_foto_centro"),
        ({**DEL_AREA, "destino": "DISTRIBUIDO", "real": 0}, "ck_cierres_foto_centro"),
        ({**DEL_AREA, "real": 5}, "ck_cierres_foto_centro"),
        ({"origen": None}, "ck_cierres_foto_centro"),
    ],
)
def test_fila_que_no_cuadra_lanza_error(
    con_cierres: Connection, cambios: dict[str, Any], error: str
) -> None:
    # Act / Assert: un motivo es solo de lo que quedó centralizado (decisiones 12, 45 y 82),
    # y sin centro solo va el presupuesto directo del área
    with pytest.raises(IntegrityError, match=error):
        con_cierres.execute(text(INSERTAR_FILA), _fila(IDS_A, **{"origen": "GEN-02", **cambios}))


@pytest.mark.parametrize(
    ("cambios", "llave"),
    [
        ({"cuenta": "4101"}, "cierres_foto_empresa_id_cuenta_fkey"),
        ({"area": IDS_B["area"]}, "cierres_foto_empresa_id_area_id_fkey"),
        ({"centro": "CC-99"}, "cierres_foto_empresa_id_centro_fkey"),
        ({"origen": "GEN-99"}, "cierres_foto_empresa_id_origen_fkey"),
        ({"cierre": IDS_B["cierre"]}, "cierres_foto_empresa_id_cierre_id_fkey"),
    ],
)
def test_fila_con_algo_de_otra_empresa_o_que_no_existe_lanza_error(
    con_cierres: Connection, cambios: dict[str, Any], llave: str
) -> None:
    # Act / Assert: 4101, el área y el cierre de B no son de A
    with pytest.raises(IntegrityError, match=llave):
        con_cierres.execute(text(INSERTAR_FILA), _fila(IDS_A, **{"origen": "GEN-02", **cambios}))


@pytest.mark.parametrize("tabla", TABLAS)
def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_sus_cierres(
    con_cierres: Connection, tabla: str
) -> None:
    # Arrange
    entrar_como_la_api(con_cierres, EMPRESA_A)
    # Act
    empresas = set(con_cierres.scalars(text(f"SELECT empresa_id FROM {tabla}")))
    # Assert
    assert empresas == {EMPRESA_A}


@pytest.mark.parametrize("tabla", TABLAS)
def test_rls_de_los_cierres_esta_activo_y_forzado(conexion: Connection, tabla: str) -> None:
    # Act: forzado, para que ni el dueño de la tabla se salte la separación por empresa
    rls = conexion.execute(
        text("SELECT relrowsecurity, relforcerowsecurity FROM pg_class WHERE relname = :tabla"),
        {"tabla": tabla},
    ).one()
    # Assert
    assert tuple(rls) == (True, True)
