import pytest
from psycopg.errors import InsufficientPrivilege
from sqlalchemy import Connection, text
from sqlalchemy.exc import DBAPIError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, entrar_como_la_api

TABLAS_CON_POLITICA_POR_EMPRESA = {
    "empresas", "areas", "cuentas", "centros", "roles",
    "ejercicios", "lineas", "montos", "periodos", "cargas", "movimientos_reales",
    "bases", "bases_vigencias", "bases_valores",
    "reglas", "reglas_fijos", "reglas_pedazos", "reglas_destinos",
    "cierres", "cierres_foto", "ajustes", "ajustes_movimientos",
}


def _codigos_de_cuentas(conexion: Connection) -> list[str]:
    return list(conexion.scalars(text("SELECT codigo FROM cuentas ORDER BY codigo")))


def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_las_cuentas_de_a(conexion: Connection) -> None:
    # Arrange: la empresa A tiene la 5204 y la B la 4101
    entrar_como_la_api(conexion, EMPRESA_A)
    # Act
    codigos = _codigos_de_cuentas(conexion)
    # Assert
    assert codigos == ["5204"]


def test_rls_con_la_empresa_a_en_la_sesion_solo_ve_su_empresa(conexion: Connection) -> None:
    # Arrange
    entrar_como_la_api(conexion, EMPRESA_A)
    # Act
    nombres = list(conexion.scalars(text("SELECT nombre FROM empresas")))
    # Assert
    assert nombres == ["Empresa A"]


def test_rls_sin_empresa_en_la_sesion_no_ve_ninguna_cuenta(conexion: Connection) -> None:
    # Arrange
    entrar_como_la_api(conexion, None)
    # Act
    codigos = _codigos_de_cuentas(conexion)
    # Assert
    assert codigos == []


def test_rls_insertar_una_cuenta_de_otra_empresa_lanza_error(conexion: Connection) -> None:
    # Arrange: la sesión es de A y la cuenta dice que es de B
    entrar_como_la_api(conexion, EMPRESA_A)
    insertar = text(
        "INSERT INTO cuentas (empresa_id, codigo, nombre, naturaleza, es_detalle) "
        "VALUES (:b, '5301', 'Vigilancia', 'GASTO', true)"
    )
    # Act / Assert
    with pytest.raises(DBAPIError) as error:
        conexion.execute(insertar, {"b": EMPRESA_B})
    # el código del error no depende del idioma del servidor, el mensaje sí
    assert isinstance(error.value.orig, InsufficientPrivilege)


def test_rls_cada_politica_por_empresa_calcula_la_empresa_en_un_select(
    conexion: Connection,
) -> None:
    # Arrange: dentro de un SELECT, Postgres calcula la empresa una vez por consulta;
    # suelta, la calcula en cada fila que lee
    consulta = text(
        "SELECT tablename, qual LIKE '%SELECT%' AND with_check LIKE '%SELECT%'"
        " FROM pg_policies WHERE policyname = 'por_empresa'"
    )
    # Act
    envueltas = dict(conexion.execute(consulta).all())
    # Assert
    assert envueltas == {tabla: True for tabla in TABLAS_CON_POLITICA_POR_EMPRESA}
