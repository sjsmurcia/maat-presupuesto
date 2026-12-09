from collections.abc import Iterator
from decimal import Decimal

import pytest
from sqlalchemy import Connection, Engine, text

from backend.seguridad import crear_hasher, verificar_password
from scripts.semilla_demo import EMPRESA_DEMO, TI, sembrar

# Argon2 barato: los parámetros de verdad pagan 64 MiB por hash.
HASHER = crear_hasher(tiempo=1, memoria_kib=8, paralelismo=1)
PASSWORD = "contraseña-de-prueba-larga"  # noqa: S105
DEL_EJERCICIO = ("ejercicios", "lineas", "bases", "reglas", "cargas", "cierres", "cierres_foto")
CONTEOS = {
    "empresas": "SELECT count(*) FROM empresas WHERE id = :e",
    "areas": "SELECT count(*) FROM areas WHERE empresa_id = :e",
    "cuentas": "SELECT count(*) FROM cuentas WHERE empresa_id = :e",
    "centros": "SELECT count(*) FROM centros WHERE empresa_id = :e",
    "usuarios": "SELECT count(*) FROM usuarios WHERE email LIKE '%@ejemplo.edu'",
    "accesos": "SELECT count(*) FROM accesos WHERE empresa_id = :e",
    "accesos_areas": "SELECT count(*) FROM accesos_areas WHERE empresa_id = :e",
    **{tabla: f"SELECT count(*) FROM {tabla} WHERE empresa_id = :e" for tabla in DEL_EJERCICIO},
}
SQL_FOTOS = (
    "SELECT c.mes, sum(f.presupuesto), sum(f.real) FROM cierres c"
    " JOIN cierres_foto f ON f.cierre_id = c.id"
    " WHERE c.empresa_id = :e GROUP BY c.mes ORDER BY c.mes"
)
SQL_REAL_VIGENTE = (
    "SELECT g.mes, count(m.id), g.ignoradas, sum(m.monto) FROM cargas g"
    " JOIN movimientos_reales m ON m.carga_id = g.id"
    " WHERE g.empresa_id = :e AND g.reemplazada_en IS NULL GROUP BY g.id ORDER BY g.mes"
)

SQL_ROL_Y_AREAS = (
    "SELECT r.codigo, count(aa.area_id) FROM usuarios u"
    " JOIN accesos a ON a.usuario_id = u.id JOIN roles r ON r.id = a.rol_id"
    " LEFT JOIN accesos_areas aa ON aa.acceso_id = a.id"
    " WHERE u.email = :m GROUP BY r.codigo"
)
SQL_DAR_ROL = (
    "UPDATE accesos SET rol_id = (SELECT id FROM roles WHERE codigo = :rol AND empresa_id IS NULL)"
    " WHERE empresa_id = :e AND usuario_id = (SELECT id FROM usuarios WHERE email = :m)"
)
SQL_DAR_AREA = (
    "INSERT INTO accesos_areas (acceso_id, empresa_id, area_id) SELECT a.id, :e, :area"
    " FROM accesos a JOIN usuarios u ON u.id = a.usuario_id WHERE a.empresa_id = :e"
    " AND u.email = :m"
)


def _dar_rol(conexion: Connection, email: str, rol: str) -> None:
    conexion.execute(text(SQL_DAR_ROL), {"e": EMPRESA_DEMO, "m": email, "rol": rol})


@pytest.fixture
def transaccion(motor: Engine) -> Iterator[Connection]:
    with motor.connect() as conexion:
        transaccion = conexion.begin()
        yield conexion
        transaccion.rollback()


def test_semilla_corrida_dos_veces_deja_una_sola_empresa_demo(transaccion: Connection) -> None:
    # Act
    sembrar(transaccion, PASSWORD, HASHER)
    sembrar(transaccion, PASSWORD, HASHER)
    # Assert
    conteos = {
        tabla: transaccion.scalar(text(sql), {"e": EMPRESA_DEMO}) for tabla, sql in CONTEOS.items()
    }
    assert conteos == {
        "empresas": 1, "areas": 5, "cuentas": 15, "centros": 7,
        "usuarios": 3, "accesos": 3, "accesos_areas": 1,
        "ejercicios": 1, "lineas": 9, "bases": 2, "reglas": 3, "cargas": 10, "cierres": 9,
        "cierres_foto": 210,  # 23 por mes, más la de las alarmas en marzo, junio y septiembre
    }


def test_semilla_deja_el_2026_aprobado_con_enero_a_septiembre_cerrados_y_su_foto(
    transaccion: Connection,
) -> None:
    # Act
    sembrar(transaccion, PASSWORD, HASHER)
    # Assert
    ejercicio = transaccion.execute(
        text("SELECT estado, ultimo_mes_cerrado FROM ejercicios WHERE empresa_id = :e"),
        {"e": EMPRESA_DEMO},
    ).one()
    fotos = transaccion.execute(text(SQL_FOTOS), {"e": EMPRESA_DEMO}).all()
    assert tuple(ejercicio) == ("APROBADO", 9)
    assert [tuple(foto) for foto in fotos] == [
        (1, Decimal("1307000.00"), Decimal("1102398.11")),
        (2, Decimal("1307000.00"), Decimal("1126212.79")),
        (3, Decimal("1307000.00"), Decimal("1332488.15")),
        (4, Decimal("1307000.00"), Decimal("1316459.84")),
        (5, Decimal("1307000.00"), Decimal("1357349.00")),
        (6, Decimal("1698000.00"), Decimal("1707163.84")),
        (7, Decimal("1307000.00"), Decimal("1404920.54")),
        (8, Decimal("1307000.00"), Decimal("1429271.51")),
        (9, Decimal("1307000.00"), Decimal("1387698.31")),
    ]


def test_semilla_deja_lo_real_de_enero_a_octubre_sin_las_lineas_de_balance(
    transaccion: Connection,
) -> None:
    # Act
    sembrar(transaccion, PASSWORD, HASHER)
    # Assert: (mes, movimientos, líneas de balance ignoradas, total con su saldo natural)
    vigentes = transaccion.execute(text(SQL_REAL_VIGENTE), {"e": EMPRESA_DEMO}).all()
    assert [tuple(carga) for carga in vigentes] == [
        (1, 9, 9, Decimal("1102398.11")),
        (2, 9, 9, Decimal("1126212.79")),
        (3, 10, 10, Decimal("1332488.15")),
        (4, 9, 9, Decimal("1316459.84")),
        (5, 9, 9, Decimal("1357349.00")),
        (6, 10, 10, Decimal("1707163.84")),
        (7, 9, 9, Decimal("1404920.54")),
        (8, 9, 9, Decimal("1429271.51")),
        (9, 10, 10, Decimal("1387698.31")),
        (10, 9, 9, Decimal("1438634.72")),
    ]


def test_semilla_el_usuario_demo_entra_con_la_contraseña_sembrada(transaccion: Connection) -> None:
    # Arrange
    sembrar(transaccion, PASSWORD, HASHER)
    consulta = text("SELECT hash_password FROM usuarios WHERE email = 'analista@ejemplo.edu'")
    # Act
    valida, _ = verificar_password(HASHER, PASSWORD, transaccion.scalar(consulta))
    # Assert
    assert valida is True


def test_semilla_trae_un_segundo_analista_que_aprueba_los_ajustes_del_primero(
    transaccion: Connection,
) -> None:
    # Arrange
    sembrar(transaccion, PASSWORD, HASHER)
    # Act
    accesos = transaccion.execute(text(SQL_ROL_Y_AREAS), {"m": "segundo.analista@ejemplo.edu"})
    # Assert: quien registra un ajuste no lo aprueba (decisión 116); ve todas las áreas (52)
    assert [tuple(acceso) for acceso in accesos] == [("analista", 0)]


def test_semilla_deja_al_analista_demo_como_el_primer_administrador_sin_areas(
    transaccion: Connection,
) -> None:
    # Arrange
    sembrar(transaccion, PASSWORD, HASHER)
    # Act
    accesos = transaccion.execute(text(SQL_ROL_Y_AREAS), {"m": "analista@ejemplo.edu"})
    # Assert: crea empresas (decisión 135) y ve todas las áreas (52)
    assert [tuple(acceso) for acceso in accesos] == [("administrador", 0)]


def test_semilla_sube_al_analista_demo_a_administrador_si_la_demo_no_tiene_ninguno(
    transaccion: Connection,
) -> None:
    # Arrange: una base sembrada antes de la decisión 135, con el analista en un área
    sembrar(transaccion, PASSWORD, HASHER)
    _dar_rol(transaccion, "analista@ejemplo.edu", "analista")
    transaccion.execute(
        text(SQL_DAR_AREA), {"e": EMPRESA_DEMO, "m": "analista@ejemplo.edu", "area": TI}
    )
    # Act
    sembrar(transaccion, PASSWORD, HASHER)
    # Assert: el primer administrador lo pone la semilla (135) y ve todas las áreas (52)
    accesos = transaccion.execute(text(SQL_ROL_Y_AREAS), {"m": "analista@ejemplo.edu"})
    assert [tuple(acceso) for acceso in accesos] == [("administrador", 0)]


def test_semilla_no_toca_al_analista_demo_si_la_demo_ya_tiene_administrador(
    transaccion: Connection,
) -> None:
    # Arrange: el administrador de la demo ya es otro
    sembrar(transaccion, PASSWORD, HASHER)
    _dar_rol(transaccion, "segundo.analista@ejemplo.edu", "administrador")
    _dar_rol(transaccion, "analista@ejemplo.edu", "analista")
    # Act
    sembrar(transaccion, PASSWORD, HASHER)
    # Assert: lo que ya existe no se toca
    accesos = transaccion.execute(text(SQL_ROL_Y_AREAS), {"m": "analista@ejemplo.edu"})
    assert [tuple(acceso) for acceso in accesos] == [("analista", 0)]
