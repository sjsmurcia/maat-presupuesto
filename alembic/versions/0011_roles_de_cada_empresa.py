"""Los roles propios de cada empresa: su empresa y la RLS de los roles (24, 30 y 131).

Revision ID: 0011
Revises: 0010
Create Date: 2026-12-07
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0011"
down_revision: str | None = "0010"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"
USUARIO_DE_LA_SESION = "NULLIF(current_setting('app.usuario_id', true), '')::uuid"
# Los del sistema van sin empresa y los ven todas; uno propio lo ve solo su empresa, y la
# API crea o cambia solo los de la empresa de la sesión (complemento de la 131, Jira MP-1).
DE_LA_EMPRESA = f"empresa_id IS NULL OR empresa_id = {EMPRESA_DE_LA_SESION}"
PROPIO = f"empresa_id = {EMPRESA_DE_LA_SESION}"
# El login todavía no eligió empresa: ve los roles de sus accesos activos, como las
# empresas (0002).
DE_SUS_ACCESOS = (
    f"id IN (SELECT rol_id FROM accesos WHERE activo AND usuario_id = {USUARIO_DE_LA_SESION})"
)


def upgrade() -> None:
    op.add_column(
        "roles", sa.Column("empresa_id", sa.Uuid(), sa.ForeignKey("empresas.id"), nullable=True)
    )
    op.create_index("ix_roles_empresa_id", "roles", ["empresa_id"])
    # FORCE hace que la regla valga también para el dueño de las tablas (0001).
    op.execute("ALTER TABLE roles ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE roles FORCE ROW LEVEL SECURITY")
    op.execute(f"CREATE POLICY por_empresa ON roles USING ({DE_LA_EMPRESA}) WITH CHECK ({PROPIO})")
    op.execute(f"CREATE POLICY por_usuario ON roles FOR SELECT USING ({DE_SUS_ACCESOS})")


def downgrade() -> None:
    op.execute("DROP POLICY por_usuario ON roles")
    op.execute("DROP POLICY por_empresa ON roles")
    op.execute("ALTER TABLE roles NO FORCE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE roles DISABLE ROW LEVEL SECURITY")
    op.drop_index("ix_roles_empresa_id", "roles")
    op.drop_column("roles", "empresa_id")
