from collections.abc import Iterator

import pytest
from sqlalchemy import Connection, Engine, text

from backend.seguridad import crear_hasher
from scripts.reiniciar_demo import main, reiniciar_ejercicio
from scripts.semilla_demo import EMPRESA_DEMO, SALIDA_ABORTADA, SemillaAbortada, sembrar

# Argon2 barato: los parámetros de verdad pagan 64 MiB por hash.
HASHER = crear_hasher(tiempo=1, memoria_kib=8, paralelismo=1)
PASSWORD = "contraseña-de-prueba-larga"  # noqa: S105
SQL_EJERCICIO = "SELECT id, estado, ultimo_mes_cerrado FROM ejercicios WHERE empresa_id = :e"
SQL_HASHES = "SELECT email, hash_password FROM usuarios WHERE email LIKE '%@ejemplo.edu'"
TABLAS = ("lineas", "cargas", "cierres", "cierres_foto", "reglas", "bases", "ajustes")


@pytest.fixture
def transaccion(motor: Engine) -> Iterator[Connection]:
    with motor.connect() as conexion:
        transaccion = conexion.begin()
        yield conexion
        transaccion.rollback()


def _contar(conexion: Connection) -> dict[str, int]:
    return {
        tabla: conexion.scalar(
            text(f"SELECT count(*) FROM {tabla} WHERE empresa_id = :e"),  # noqa: S608
            {"e": EMPRESA_DEMO},
        )
        for tabla in TABLAS
    }


def test_reiniciar_ejercicio_lo_vuelve_a_armar_como_lo_deja_la_semilla(
    transaccion: Connection,
) -> None:
    # Arrange
    sembrar(transaccion, PASSWORD, HASHER)
    antes = transaccion.execute(text(SQL_EJERCICIO), {"e": EMPRESA_DEMO}).one()
    conteos_antes = _contar(transaccion)
    # Act
    reiniciar_ejercicio(transaccion)
    # Assert: otro ejercicio, con lo mismo que deja la semilla
    despues = transaccion.execute(text(SQL_EJERCICIO), {"e": EMPRESA_DEMO}).one()
    assert despues.id != antes.id
    assert (despues.estado, despues.ultimo_mes_cerrado) == (antes.estado, antes.ultimo_mes_cerrado)
    assert _contar(transaccion) == conteos_antes


def test_reiniciar_ejercicio_no_toca_las_contraseñas_de_los_usuarios(
    transaccion: Connection,
) -> None:
    # Arrange
    sembrar(transaccion, PASSWORD, HASHER)
    antes = sorted(transaccion.execute(text(SQL_HASHES)).all())
    # Act
    reiniciar_ejercicio(transaccion)
    # Assert
    assert sorted(transaccion.execute(text(SQL_HASHES)).all()) == antes


def test_reiniciar_ejercicio_sin_la_semilla_lanza_error(transaccion: Connection) -> None:
    with pytest.raises(SemillaAbortada, match="corre primero la semilla"):
        reiniciar_ejercicio(transaccion)


def test_main_fuera_de_dev_sin_permiso_sale_sin_tocar_la_base() -> None:
    # Act
    with pytest.raises(SystemExit) as salida:
        main({"MP_ENTORNO": "azure", "DATABASE_URL": "postgresql://x@h/db"})
    # Assert
    assert salida.value.code == SALIDA_ABORTADA
