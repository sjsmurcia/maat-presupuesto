"""Las tablas de los ajustes y de sus movimientos (decisiones 114 a 117)."""

import uuid
from typing import Any

import pytest
from sqlalchemy import Connection, text
from sqlalchemy.exc import IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, entrar_como_la_api

REGISTRA = uuid.UUID("00000000-0000-0000-0000-0000000000f1")
APRUEBA = uuid.UUID("00000000-0000-0000-0000-0000000000f2")
TABLAS = ("ajustes", "ajustes_movimientos")


def _ids(empresa: uuid.UUID, letra: str, cuenta: str) -> dict[str, Any]:
    return {
        "e": empresa, "cuenta": cuenta,
        **{
            nombre: uuid.UUID(f"00000000-0000-0000-0000-0000000{letra}000{numero}")
            for numero, nombre in enumerate(("area", "ejercicio", "linea", "ajuste"), start=1)
        },
    }


IDS_A = _ids(EMPRESA_A, "a", "5204")
IDS_B = _ids(EMPRESA_B, "b", "4101")
SIEMBRA_POR_EMPRESA = (
    "INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:area, :e, 'TI', 'TI')",
    "INSERT INTO ejercicios (id, empresa_id, anio, estado, aprobado_en)"
    " VALUES (:ejercicio, :e, 2027, 'APROBADO', now())",
    "INSERT INTO lineas (id, empresa_id, ejercicio_id, cuenta, descripcion, area_id)"
    " VALUES (:linea, :e, :ejercicio, :cuenta, 'Nube', :area)",
    "INSERT INTO ajustes (id, empresa_id, ejercicio_id, tipo, motivo, registrado_por)"
    " VALUES (:ajuste, :e, :ejercicio, 'AUMENTO', 'Más servidores', :registra)",
    "INSERT INTO ajustes_movimientos (ajuste_id, orden, empresa_id, linea_id, mes, monto)"
    " VALUES (:ajuste, 1, :e, :linea, 3, 500.00)",
)
COLUMNAS = (
    "id", "empresa_id", "ejercicio_id", "tipo", "estado", "motivo", "registrado_por",
    "aprobado_por", "aprobado_en", "rechazado_por", "rechazado_en", "motivo_del_rechazo",
    "anula_id",
)
INSERTAR_AJUSTE = (
    f"INSERT INTO ajustes ({', '.join(COLUMNAS)}) VALUES ({', '.join(f':{c}' for c in COLUMNAS)})"
)
INSERTAR_MOVIMIENTO = (
    "INSERT INTO ajustes_movimientos (ajuste_id, orden, empresa_id, linea_id, mes, monto)"
    " VALUES (:ajuste, :orden, :e, :linea, :mes, 100.00)"
)
APROBADO = {"estado": "APROBADO", "aprobado_por": APRUEBA, "aprobado_en": "2027-03-10T10:00Z"}
RECHAZO = {
    "rechazado_por": APRUEBA, "rechazado_en": "2027-03-10T10:00Z",
    "motivo_del_rechazo": "No hay fondos",
}


def _ajuste(**cambios: Any) -> dict[str, Any]:
    """Un aumento pendiente de la empresa A, con lo que cambie el test."""
    vacias = dict.fromkeys(COLUMNAS)
    return {
        **vacias, "id": uuid.uuid4(), "empresa_id": EMPRESA_A,
        "ejercicio_id": IDS_A["ejercicio"], "tipo": "AUMENTO", "estado": "PENDIENTE",
        "motivo": "Más servidores", "registrado_por": REGISTRA, **cambios,
    }


@pytest.fixture
def con_ajustes(conexion: Connection) -> Connection:
    """Cada empresa con su 2027 aprobado, una línea y un aumento pendiente de marzo."""
    conexion.execute(
        text(
            "INSERT INTO usuarios (id, email, hash_password) VALUES"
            " (:registra, 'registra@ejemplo.edu', 'x'), (:aprueba, 'aprueba@ejemplo.edu', 'x')"
        ),
        {"registra": REGISTRA, "aprueba": APRUEBA},
    )
    for ids in (IDS_A, IDS_B):
        for sentencia in SIEMBRA_POR_EMPRESA:
            conexion.execute(text(sentencia), {**ids, "registra": REGISTRA})
    return conexion


def test_ajuste_nuevo_queda_pendiente_con_su_fecha_de_registro(con_ajustes: Connection) -> None:
    # Act
    fila = con_ajustes.execute(
        text("SELECT estado, registrado_en IS NOT NULL FROM ajustes WHERE id = :ajuste"), IDS_A
    ).one()
    # Assert
    assert tuple(fila) == ("PENDIENTE", True)


@pytest.mark.parametrize("cambios", [APROBADO, {"estado": "RECHAZADO", **RECHAZO}])
def test_ajuste_aprobado_o_rechazado_por_otro_usuario_se_guarda(
    con_ajustes: Connection, cambios: dict[str, Any]
) -> None:
    # Act
    con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**cambios))
    # Assert
    estados = con_ajustes.scalars(text("SELECT estado FROM ajustes WHERE empresa_id = :e"), IDS_A)
    assert sorted(estados) == sorted(["PENDIENTE", cambios["estado"]])


@pytest.mark.parametrize(
    ("cambios", "error"),
    [
        ({"tipo": "SUPLEMENTO"}, "ck_ajustes_tipo"),
        ({"estado": "ANULADO"}, "ck_ajustes_estado"),
        ({"motivo": "  "}, "\"ck_ajustes_motivo\""),
        ({"estado": "RECHAZADO", **RECHAZO, "motivo_del_rechazo": " "}, "ck_ajustes_motivo_del"),
        ({"estado": "APROBADO"}, "ck_ajustes_aprobado"),
        ({**APROBADO, "aprobado_en": None}, "ck_ajustes_aprobado"),
        ({**APROBADO, "estado": "PENDIENTE"}, "ck_ajustes_aprobado"),
        ({"estado": "RECHAZADO", **RECHAZO, "motivo_del_rechazo": None}, "ck_ajustes_rechazado"),
        (RECHAZO, "ck_ajustes_rechazado"),
        ({**APROBADO, **RECHAZO}, "ck_ajustes_rechazado"),
    ],
)
def test_ajuste_con_un_estado_que_no_cuadra_lanza_error(
    con_ajustes: Connection, cambios: dict[str, Any], error: str
) -> None:
    # Act / Assert: el rechazo lleva su motivo (decisión 116)
    with pytest.raises(IntegrityError, match=error):
        con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**cambios))


@pytest.mark.parametrize(
    "cambios",
    [
        {**APROBADO, "aprobado_por": REGISTRA},
        {"estado": "RECHAZADO", **RECHAZO, "rechazado_por": REGISTRA},
    ],
)
def test_ajuste_aprobado_o_rechazado_por_quien_lo_registro_lanza_error(
    con_ajustes: Connection, cambios: dict[str, Any]
) -> None:
    # Act / Assert: cuatro ojos (decisión 116)
    with pytest.raises(IntegrityError, match="ck_ajustes_cuatro_ojos"):
        con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**cambios))


def test_ajuste_que_se_anula_a_si_mismo_lanza_error(con_ajustes: Connection) -> None:
    # Arrange
    mismo = uuid.uuid4()
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_ajustes_anula"):
        con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(id=mismo, anula_id=mismo))


def test_ajuste_anulado_dos_veces_lanza_error(con_ajustes: Connection) -> None:
    # Arrange: la primera anulación sigue pendiente
    al_reves = {"tipo": "REBAJA", "anula_id": IDS_A["ajuste"]}
    con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**al_reves))
    # Act / Assert: un ajuste se anula una vez (decisión 115)
    with pytest.raises(IntegrityError, match="ux_ajustes_anulacion"):
        con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**al_reves))


def test_ajuste_con_su_anulacion_rechazada_se_puede_anular_otra_vez(
    con_ajustes: Connection,
) -> None:
    # Arrange
    al_reves = {"tipo": "REBAJA", "anula_id": IDS_A["ajuste"]}
    con_ajustes.execute(
        text(INSERTAR_AJUSTE), _ajuste(**al_reves, estado="RECHAZADO", **RECHAZO)
    )
    # Act
    con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**al_reves))
    # Assert
    anulaciones = con_ajustes.scalar(
        text("SELECT count(*) FROM ajustes WHERE anula_id = :ajuste"), IDS_A
    )
    assert anulaciones == 2


@pytest.mark.parametrize(
    ("cambios", "llave"),
    [
        ({"ejercicio_id": IDS_B["ejercicio"]}, "ajustes_empresa_id_ejercicio_id_fkey"),
        ({"anula_id": IDS_B["ajuste"]}, "ajustes_empresa_id_anula_id_fkey"),
    ],
)
def test_ajuste_con_algo_de_otra_empresa_lanza_error(
    con_ajustes: Connection, cambios: dict[str, Any], llave: str
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match=llave):
        con_ajustes.execute(text(INSERTAR_AJUSTE), _ajuste(**cambios))


@pytest.mark.parametrize(
    ("cambios", "error"),
    [
        ({"mes": 0}, "ck_ajustes_movimientos_mes"),
        ({"mes": 13}, "ck_ajustes_movimientos_mes"),
        ({"orden": 0}, "ck_ajustes_movimientos_orden"),
        ({"orden": 1}, "ajustes_movimientos_pkey"),
        ({"linea": IDS_B["linea"]}, "ajustes_movimientos_empresa_id_linea_id_fkey"),
        ({"ajuste": IDS_B["ajuste"]}, "ajustes_movimientos_empresa_id_ajuste_id_fkey"),
    ],
)
def test_movimiento_que_no_cuadra_o_de_otra_empresa_lanza_error(
    con_ajustes: Connection, cambios: dict[str, Any], error: str
) -> None:
    # Act / Assert: la línea y el ajuste de B no son de A
    with pytest.raises(IntegrityError, match=error):
        con_ajustes.execute(text(INSERTAR_MOVIMIENTO), {**IDS_A, "orden": 2, "mes": 4, **cambios})


@pytest.mark.parametrize(("ajuste", "guardado"), [(IDS_A["ajuste"], True), (None, False)])
def test_linea_guarda_el_ajuste_que_la_creo(
    con_ajustes: Connection, ajuste: uuid.UUID | None, guardado: bool
) -> None:
    # Act: una línea creada por un ajuste tiene su original en cero (decisión 114)
    con_ajustes.execute(
        text(
            "INSERT INTO lineas (empresa_id, ejercicio_id, cuenta, descripcion, area_id,"
            " creada_por_ajuste_id) VALUES (:e, :ejercicio, :cuenta, 'Nube nueva', :area, :de)"
        ),
        {**IDS_A, "de": ajuste},
    )
    # Assert
    creada = con_ajustes.scalar(
        text("SELECT creada_por_ajuste_id IS NOT NULL FROM lineas WHERE descripcion = 'Nube nueva'")
    )
    assert creada is guardado


def test_linea_creada_por_un_ajuste_de_otra_empresa_lanza_error(con_ajustes: Connection) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="lineas_empresa_id_creada_por_ajuste_id_fkey"):
        con_ajustes.execute(
            text("UPDATE lineas SET creada_por_ajuste_id = :otro WHERE id = :linea"),
            {**IDS_A, "otro": IDS_B["ajuste"]},
        )


@pytest.mark.parametrize("tabla", TABLAS)
def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_sus_ajustes(
    con_ajustes: Connection, tabla: str
) -> None:
    # Arrange
    entrar_como_la_api(con_ajustes, EMPRESA_A)
    # Act
    empresas = set(con_ajustes.scalars(text(f"SELECT empresa_id FROM {tabla}")))
    # Assert
    assert empresas == {EMPRESA_A}


@pytest.mark.parametrize("tabla", TABLAS)
def test_rls_de_los_ajustes_esta_activo_y_forzado(conexion: Connection, tabla: str) -> None:
    # Act: forzado, para que ni el dueño de la tabla se salte la separación por empresa
    rls = conexion.execute(
        text("SELECT relrowsecurity, relforcerowsecurity FROM pg_class WHERE relname = :tabla"),
        {"tabla": tabla},
    ).one()
    # Assert
    assert tuple(rls) == (True, True)


PROPONER = (
    "INSERT INTO ajustes_movimientos (ajuste_id, orden, empresa_id, linea_id, mes, monto,"
    " cuenta, descripcion, area_id, generico)"
    " VALUES (:ajuste, 2, :e, :linea, 4, 100.00, :cuenta, :descripcion, :area, :generico)"
)
PROPUESTA = {"linea": None, "descripcion": "Nube nueva", "generico": None}


def test_movimiento_que_propone_una_linea_nueva_se_guarda_sin_linea(
    con_ajustes: Connection,
) -> None:
    # Act: la línea nace al aprobar el ajuste (decisiones 114 y 116)
    con_ajustes.execute(text(PROPONER), {**IDS_A, **PROPUESTA})
    # Assert
    guardado = con_ajustes.execute(
        text("SELECT linea_id, cuenta, descripcion FROM ajustes_movimientos WHERE orden = 2")
    ).one()
    assert tuple(guardado) == (None, "5204", "Nube nueva")


@pytest.mark.parametrize(
    ("cambios", "error"),
    [
        ({"cuenta": None, "descripcion": None, "area": None}, "ck_ajustes_movimientos_linea"),
        ({"descripcion": None}, "ck_ajustes_movimientos_propuesta"),
        ({"area": None}, "ck_ajustes_movimientos_propuesta"),
        (
            {"linea": IDS_A["linea"], "cuenta": None, "descripcion": None, "area": None,
             "generico": "CC-1920"},
            "ck_ajustes_movimientos_propuesta",
        ),
        ({"area": IDS_B["area"]}, "ajustes_movimientos_empresa_id_area_id_fkey"),
        ({"cuenta": "9999"}, "ajustes_movimientos_empresa_id_cuenta_fkey"),
    ],
)
def test_movimiento_sin_linea_ni_una_propuesta_completa_de_su_empresa_lanza_error(
    con_ajustes: Connection, cambios: dict[str, Any], error: str
) -> None:
    # Act / Assert: va a una línea o propone una con cuenta, descripción y responsable
    with pytest.raises(IntegrityError, match=error):
        con_ajustes.execute(text(PROPONER), {**IDS_A, **PROPUESTA, **cambios})
