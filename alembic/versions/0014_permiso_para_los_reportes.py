"""El permiso que deja ver los reportes, para los tres roles del sistema (52, 135 y 136).

Revision ID: 0014
Revises: 0013
Create Date: 2026-12-08
"""

from collections.abc import Sequence

from alembic import op

revision: str = "0014"
down_revision: str | None = "0013"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

CODIGO = "reportes.ver"
NOMBRE = "Ver los reportes"
# El administrador lleva lo del analista (decisión 135); el responsable, solo de sus áreas.
ROLES = "('administrador', 'analista', 'responsable')"


def upgrade() -> None:
    # Va en una migración y no en la semilla: toda base lo necesita, también la de Azure.
    op.execute(f"INSERT INTO permisos (codigo, nombre) VALUES ('{CODIGO}', '{NOMBRE}')")
    op.execute(
        "INSERT INTO roles_permisos (rol_id, permiso_id)"
        " SELECT r.id, p.id FROM roles r CROSS JOIN permisos p"
        f" WHERE r.codigo IN {ROLES} AND r.empresa_id IS NULL AND p.codigo = '{CODIGO}'"
    )


def downgrade() -> None:
    # También se lo quita a los roles propios que lo hayan recibido.
    op.execute(
        "DELETE FROM roles_permisos WHERE permiso_id IN"
        f" (SELECT id FROM permisos WHERE codigo = '{CODIGO}')"
    )
    op.execute(f"DELETE FROM permisos WHERE codigo = '{CODIGO}'")
