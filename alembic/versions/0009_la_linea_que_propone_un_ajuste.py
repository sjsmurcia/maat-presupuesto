"""La línea nueva que propone un movimiento de un ajuste: nace al aprobarlo (114 y 116).

Revision ID: 0009
Revises: 0008
Create Date: 2026-12-05
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0009"
down_revision: str | None = "0008"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

TABLA = "ajustes_movimientos"
# Lo que identifica la línea propuesta, como en la captura (decisión 35), y su genérico.
COLUMNAS = {
    "cuenta": sa.String(30),
    "descripcion": sa.String(200),
    "area_id": sa.Uuid(),
    "generico": sa.String(30),
}
# (columnas, tabla y columnas a las que apunta): todo de la misma empresa.
LLAVES = (
    (["empresa_id", "cuenta"], "cuentas", ["empresa_id", "codigo"]),
    (["empresa_id", "area_id"], "areas", ["empresa_id", "id"]),
    (["empresa_id", "generico"], "centros", ["empresa_id", "codigo"]),
)
# Va a una línea, o propone una; al aprobar, la línea se crea y el movimiento la apunta.
CHEQUEOS = {
    "ck_ajustes_movimientos_linea": "linea_id IS NOT NULL OR cuenta IS NOT NULL",
    "ck_ajustes_movimientos_propuesta": (
        "(cuenta IS NULL) = (descripcion IS NULL) AND (cuenta IS NULL) = (area_id IS NULL)"
        " AND (generico IS NULL OR cuenta IS NOT NULL)"
    ),
}


def upgrade() -> None:
    op.alter_column(TABLA, "linea_id", nullable=True)
    for nombre, tipo in COLUMNAS.items():
        op.add_column(TABLA, sa.Column(nombre, tipo, nullable=True))
    for columnas, tabla, apuntadas in LLAVES:
        op.create_foreign_key(_nombre_de_la_llave(columnas), TABLA, tabla, columnas, apuntadas)
    for nombre, condicion in CHEQUEOS.items():
        op.create_check_constraint(nombre, TABLA, condicion)


def downgrade() -> None:
    for nombre in CHEQUEOS:
        op.drop_constraint(nombre, TABLA, type_="check")
    for columnas, _, _ in LLAVES:
        op.drop_constraint(_nombre_de_la_llave(columnas), TABLA, type_="foreignkey")
    for nombre in COLUMNAS:
        op.drop_column(TABLA, nombre)
    op.alter_column(TABLA, "linea_id", nullable=False)


def _nombre_de_la_llave(columnas: list[str]) -> str:
    """El nombre que Postgres le daría, para que coincida con el modelo."""
    return f"{TABLA}_{'_'.join(columnas)}_fkey"
