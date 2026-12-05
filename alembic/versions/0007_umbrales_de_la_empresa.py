"""Los umbrales de la lectura en cada empresa, con 100 y 90 de inicio (47 y 104).

Revision ID: 0007
Revises: 0006
Create Date: 2026-12-05
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0007"
down_revision: str | None = "0006"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

# Entre los dos umbrales la lectura es «dentro» (presupuesto.lectura).
UMBRALES_EN_ORDEN = "0 <= umbral_inferior AND umbral_inferior <= umbral_superior"


def upgrade() -> None:
    op.add_column(
        "empresas", sa.Column("umbral_superior", sa.Numeric(), nullable=False, server_default="100")
    )
    op.add_column(
        "empresas", sa.Column("umbral_inferior", sa.Numeric(), nullable=False, server_default="90")
    )
    op.create_check_constraint("ck_empresas_umbrales", "empresas", UMBRALES_EN_ORDEN)


def downgrade() -> None:
    op.drop_constraint("ck_empresas_umbrales", "empresas", type_="check")
    op.drop_column("empresas", "umbral_inferior")
    op.drop_column("empresas", "umbral_superior")
