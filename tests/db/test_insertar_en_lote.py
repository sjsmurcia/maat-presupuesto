"""Guardar muchas filas con el ORM manda un INSERT por lote, no uno por fila."""

from sqlalchemy import Connection, event
from sqlalchemy.orm import Session

from backend.db.modelos import Area, Base
from tests.db.base_de_pruebas import EMPRESA_A


def _inserts_en(conexion: Connection, tabla: str) -> list[str]:
    """Anota cada INSERT que la conexión manda a la tabla."""
    sentencias: list[str] = []

    def _anotar(_conexion, _cursor, sql: str, *_) -> None:
        if sql.startswith(f"INSERT INTO {tabla} "):
            sentencias.append(sql)

    event.listen(conexion, "before_cursor_execute", _anotar)
    return sentencias


def test_insertar_tres_areas_con_el_orm_manda_un_solo_insert(conexion: Connection) -> None:
    # Arrange: si el id lo pusiera solo la base, el ORM lo leería de vuelta fila por fila
    areas = [Area(empresa_id=EMPRESA_A, codigo=f"A{n}", nombre=f"Área {n}") for n in range(3)]
    inserts = _inserts_en(conexion, "areas")
    # Act
    with Session(bind=conexion, join_transaction_mode="create_savepoint") as sesion:
        sesion.add_all(areas)
        sesion.flush()
    # Assert
    assert len(inserts) == 1


def test_insertar_cada_id_que_genera_la_base_tambien_lo_genera_python() -> None:
    # Arrange
    ids = [tabla.c.id for tabla in Base.metadata.tables.values() if "id" in tabla.c]
    # Act
    sin_el_de_python = [c.table.name for c in ids if c.server_default and c.default is None]
    # Assert
    assert sin_el_de_python == []
