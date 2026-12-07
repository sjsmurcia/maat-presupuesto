"""El permiso que administra los usuarios y sus roles, y los roles por áreas (30, 52 y 131).

Revision ID: 0010
Revises: 0009
Create Date: 2026-12-07
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0010"
down_revision: str | None = "0009"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

CODIGO = "usuarios.editar"
NOMBRE = "Administrar los usuarios y sus roles"


def upgrade() -> None:
    # Va en una migración y no en la semilla: toda base lo necesita, también la de Azure.
    op.execute(f"INSERT INTO permisos (codigo, nombre) VALUES ('{CODIGO}', '{NOMBRE}')")
    op.execute(
        "INSERT INTO roles_permisos (rol_id, permiso_id)"
        " SELECT r.id, p.id FROM roles r CROSS JOIN permisos p"
        f" WHERE r.codigo = 'analista' AND p.codigo = '{CODIGO}'"
    )
    op.add_column(
        "roles",
        sa.Column("por_areas", sa.Boolean(), nullable=False, server_default=sa.text("false")),
    )
    op.execute("UPDATE roles SET por_areas = true WHERE codigo = 'responsable'")


def downgrade() -> None:
    op.drop_column("roles", "por_areas")
    op.execute(
        "DELETE FROM roles_permisos WHERE permiso_id IN"
        f" (SELECT id FROM permisos WHERE codigo = '{CODIGO}')"
    )
    op.execute(f"DELETE FROM permisos WHERE codigo = '{CODIGO}'")
