"""El código de un rol es único en su empresa y no repite uno del sistema (30 y 131).

Revision ID: 0012
Revises: 0011
Create Date: 2026-12-07
"""

from collections.abc import Sequence

from alembic import op

revision: str = "0012"
down_revision: str | None = "0011"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# Los que siembra la 0002. Uno propio no los repite, para que no se confunda con ellos
# (complemento de la 131, Jira MP-1).
DEL_SISTEMA = "empresa_id IS NULL OR codigo NOT IN ('analista', 'responsable')"


def upgrade() -> None:
    op.drop_constraint("roles_codigo_key", "roles", type_="unique")
    op.create_unique_constraint("roles_empresa_id_codigo_key", "roles", ["empresa_id", "codigo"])
    # La única de arriba no compara los del sistema: van sin empresa, y NULL no se repite.
    op.create_index(
        "ux_roles_codigo_del_sistema", "roles", ["codigo"], unique=True,
        postgresql_where="empresa_id IS NULL",
    )
    op.create_check_constraint("ck_roles_codigo_propio", "roles", DEL_SISTEMA)


def downgrade() -> None:
    op.drop_constraint("ck_roles_codigo_propio", "roles", type_="check")
    op.drop_index("ux_roles_codigo_del_sistema", "roles")
    op.drop_constraint("roles_empresa_id_codigo_key", "roles", type_="unique")
    op.create_unique_constraint("roles_codigo_key", "roles", ["codigo"])
