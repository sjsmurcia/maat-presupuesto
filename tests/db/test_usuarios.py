import uuid

import pytest
from psycopg.errors import InsufficientPrivilege
from sqlalchemy import Connection, text
from sqlalchemy.exc import DBAPIError, IntegrityError

from tests.db.base_de_pruebas import EMPRESA_A, EMPRESA_B, ROL_SIN_BYPASS, entrar_como_la_api

USUARIO = uuid.UUID("00000000-0000-0000-0000-0000000000a1")
AREA_DE_B = uuid.UUID("00000000-0000-0000-0000-0000000000b1")


def _permisos_del_rol(conexion: Connection, rol: str) -> list[str]:
    consulta = text(
        "SELECT p.codigo FROM roles r JOIN roles_permisos rp ON rp.rol_id = r.id"
        " JOIN permisos p ON p.id = rp.permiso_id WHERE r.codigo = :rol ORDER BY p.codigo"
    )
    return list(conexion.scalars(consulta, {"rol": rol}))


def _dar_acceso(conexion: Connection, empresa_id: uuid.UUID) -> uuid.UUID:
    conexion.execute(
        text("INSERT INTO usuarios (id, email, hash_password) VALUES (:u, 'a@ejemplo.edu', 'x')"),
        {"u": USUARIO},
    )
    return conexion.scalar(
        text(
            "INSERT INTO accesos (usuario_id, empresa_id, rol_id)"
            " SELECT :u, :e, id FROM roles WHERE codigo = 'responsable' RETURNING id"
        ),
        {"u": USUARIO, "e": empresa_id},
    )


def test_usuarios_el_analista_tiene_los_once_permisos(conexion: Connection) -> None:
    # Act
    permisos = _permisos_del_rol(conexion, "analista")
    # Assert
    assert permisos == [
        "catalogo.editar", "cierre.ejecutar", "presupuesto.ajustar", "presupuesto.aprobar",
        "presupuesto.editar", "presupuesto.ver", "real.cargar", "reglas.editar", "reportes.ver",
        "tablero.ver", "usuarios.editar",
    ]


def test_usuarios_el_administrador_tiene_los_del_analista_y_crear_empresas(
    conexion: Connection,
) -> None:
    # Act
    permisos = _permisos_del_rol(conexion, "administrador")
    # Assert: el único que crea empresas (decisión 135)
    assert permisos == sorted([*_permisos_del_rol(conexion, "analista"), "empresas.crear"])


def test_usuarios_el_responsable_solo_ve_presupuesto_tablero_y_reportes(
    conexion: Connection,
) -> None:
    # Act
    permisos = _permisos_del_rol(conexion, "responsable")
    # Assert
    assert permisos == ["presupuesto.ver", "reportes.ver", "tablero.ver"]


def test_usuarios_solo_el_responsable_es_por_areas(conexion: Connection) -> None:
    # Act
    consulta = text("SELECT codigo, por_areas FROM roles ORDER BY codigo")
    roles = [tuple(fila) for fila in conexion.execute(consulta)]
    # Assert
    assert roles == [("administrador", False), ("analista", False), ("responsable", True)]


def test_usuarios_area_de_otra_empresa_en_un_acceso_lanza_error(conexion: Connection) -> None:
    # Arrange: el acceso es de la empresa A y el área es de la B
    acceso = _dar_acceso(conexion, EMPRESA_A)
    conexion.execute(
        text("INSERT INTO areas (id, empresa_id, codigo, nombre) VALUES (:a, :b, 'TI', 'TI')"),
        {"a": AREA_DE_B, "b": EMPRESA_B},
    )
    insertar = text(
        "INSERT INTO accesos_areas (acceso_id, empresa_id, area_id) VALUES (:acc, :a, :area)"
    )
    # Act / Assert
    with pytest.raises(IntegrityError, match="accesos_areas"):
        conexion.execute(insertar, {"acc": acceso, "a": EMPRESA_A, "area": AREA_DE_B})


def test_usuarios_con_el_usuario_en_la_sesion_solo_ve_las_empresas_de_sus_accesos(
    conexion: Connection,
) -> None:
    # Arrange: tiene acceso a A y no a B, y todavía no eligió empresa
    _dar_acceso(conexion, EMPRESA_A)
    conexion.execute(text(f"SET LOCAL ROLE {ROL_SIN_BYPASS}"))
    conexion.execute(text("SELECT set_config('app.usuario_id', :u, true)"), {"u": str(USUARIO)})
    # Act
    empresas = list(conexion.scalars(text("SELECT id FROM empresas")))
    # Assert
    assert empresas == [EMPRESA_A]


def _crear_rol(conexion: Connection, codigo: str, empresa_id: uuid.UUID) -> uuid.UUID:
    """Un rol propio de la empresa, creado como dueño de la base, sin la RLS."""
    return conexion.scalar(
        text("INSERT INTO roles (codigo, nombre, empresa_id) VALUES (:c, :c, :e) RETURNING id"),
        {"c": codigo, "e": empresa_id},
    )


def _codigos_de_roles(conexion: Connection) -> list[str]:
    return list(conexion.scalars(text("SELECT codigo FROM roles ORDER BY codigo")))


def test_roles_con_la_empresa_a_en_la_sesion_ve_los_del_sistema_y_los_de_a(
    conexion: Connection,
) -> None:
    # Arrange: un rol propio de A y otro de B (Jira MP-1, comentario 10379)
    _crear_rol(conexion, "auditor_a", EMPRESA_A)
    _crear_rol(conexion, "auditor_b", EMPRESA_B)
    entrar_como_la_api(conexion, EMPRESA_A)
    # Act
    codigos = _codigos_de_roles(conexion)
    # Assert
    assert codigos == ["administrador", "analista", "auditor_a", "responsable"]


def test_roles_sin_empresa_en_la_sesion_solo_ve_los_del_sistema(conexion: Connection) -> None:
    # Arrange
    _crear_rol(conexion, "auditor_a", EMPRESA_A)
    entrar_como_la_api(conexion, None)
    # Act
    codigos = _codigos_de_roles(conexion)
    # Assert
    assert codigos == ["administrador", "analista", "responsable"]


@pytest.mark.parametrize("empresa", [EMPRESA_B, None], ids=["de otra empresa", "del sistema"])
def test_roles_crear_uno_que_no_es_de_la_empresa_lanza_error(
    conexion: Connection, empresa: uuid.UUID | None
) -> None:
    # Arrange: la sesión es de A
    entrar_como_la_api(conexion, EMPRESA_A)
    insertar = text("INSERT INTO roles (codigo, nombre, empresa_id) VALUES ('otro', 'Otro', :e)")
    # Act / Assert
    with pytest.raises(DBAPIError) as error:
        conexion.execute(insertar, {"e": empresa})
    # el código del error no depende del idioma del servidor, el mensaje sí
    assert isinstance(error.value.orig, InsufficientPrivilege)


def test_roles_el_mismo_codigo_dos_veces_en_una_empresa_lanza_error(conexion: Connection) -> None:
    # Arrange: el código es único dentro de su empresa (Jira MP-1, comentario 10381)
    _crear_rol(conexion, "auditor", EMPRESA_A)
    # Act / Assert
    with pytest.raises(IntegrityError, match="roles_empresa_id_codigo_key"):
        _crear_rol(conexion, "auditor", EMPRESA_A)


def test_roles_el_mismo_codigo_en_dos_empresas_queda_en_las_dos(conexion: Connection) -> None:
    # Arrange
    _crear_rol(conexion, "auditor", EMPRESA_A)
    # Act
    _crear_rol(conexion, "auditor", EMPRESA_B)
    # Assert
    assert _codigos_de_roles(conexion) == [
        "administrador", "analista", "auditor", "auditor", "responsable"
    ]


@pytest.mark.parametrize("codigo", ["analista", "responsable", "administrador"])
def test_roles_uno_propio_con_el_codigo_de_uno_del_sistema_lanza_error(
    conexion: Connection, codigo: str
) -> None:
    # Act / Assert
    with pytest.raises(IntegrityError, match="ck_roles_codigo_propio"):
        _crear_rol(conexion, codigo, EMPRESA_A)


def test_roles_otro_del_sistema_con_un_codigo_que_ya_existe_lanza_error(
    conexion: Connection,
) -> None:
    # Arrange: los del sistema van sin empresa, y entre ellos el código tampoco se repite
    insertar = text("INSERT INTO roles (codigo, nombre) VALUES ('analista', 'Otro analista')")
    # Act / Assert
    with pytest.raises(IntegrityError, match="ux_roles_codigo_del_sistema"):
        conexion.execute(insertar)


def test_roles_con_el_usuario_en_la_sesion_ve_los_de_sus_accesos(conexion: Connection) -> None:
    # Arrange: su acceso a A lleva un rol propio de A, y todavía no eligió empresa
    rol = _crear_rol(conexion, "auditor_a", EMPRESA_A)
    _crear_rol(conexion, "auditor_b", EMPRESA_B)
    acceso = _dar_acceso(conexion, EMPRESA_A)
    conexion.execute(text("UPDATE accesos SET rol_id = :r WHERE id = :a"), {"r": rol, "a": acceso})
    conexion.execute(text(f"SET LOCAL ROLE {ROL_SIN_BYPASS}"))
    conexion.execute(text("SELECT set_config('app.usuario_id', :u, true)"), {"u": str(USUARIO)})
    # Act
    codigos = _codigos_de_roles(conexion)
    # Assert: los del sistema y el de su acceso, no el de B
    assert codigos == ["administrador", "analista", "auditor_a", "responsable"]
