"""Lo real: las cargas del archivo de cada mes y sus movimientos, separados por empresa (68 a 71).

Revision ID: 0004
Revises: 0003
Create Date: 2026-12-04
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0004"
down_revision: str | None = "0003"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_NUEVO = sa.text("gen_random_uuid()")
TABLAS_DE_LO_REAL = ("cargas", "movimientos_reales")
# Igual que en la 0001: sin la empresa en la sesión no se ve nada.
EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"


def upgrade() -> None:
    _crear_cargas()
    _crear_movimientos_reales()
    _activar_rls()


def downgrade() -> None:
    for tabla in reversed(TABLAS_DE_LO_REAL):
        op.drop_table(tabla)


def _crear_cargas() -> None:
    op.create_table(
        "cargas",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("ejercicio_id", sa.Uuid(), nullable=False),
        sa.Column("mes", sa.SmallInteger(), nullable=False),
        sa.Column("archivo", sa.String(200), nullable=False),
        sa.Column("subido_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=False),
        sa.Column(
            "subido_en", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")
        ),
        sa.Column("ignoradas", sa.Integer(), nullable=False, server_default=sa.text("0")),
        sa.Column("reemplazada_en", sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.CheckConstraint("mes BETWEEN 1 AND 12", name="ck_cargas_mes"),
        sa.CheckConstraint("ignoradas >= 0", name="ck_cargas_ignoradas"),
    )
    op.create_index(
        "ux_cargas_vigente", "cargas", ["ejercicio_id", "mes"], unique=True,
        postgresql_where=sa.text("reemplazada_en IS NULL"),
    )


def _crear_movimientos_reales() -> None:
    op.create_table(
        "movimientos_reales",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("carga_id", sa.Uuid(), nullable=False),
        sa.Column("fila", sa.Integer(), nullable=False),
        sa.Column("comprobante", sa.String(30), nullable=False),
        sa.Column("fecha", sa.Date(), nullable=False),
        sa.Column("descripcion", sa.String(200), nullable=False),
        sa.Column("descripcion_linea", sa.String(200), nullable=True),
        sa.Column("cuenta", sa.String(30), nullable=False),
        sa.Column("centro", sa.String(30), nullable=False),
        sa.Column("debe", sa.Numeric(14, 2), nullable=False),
        sa.Column("haber", sa.Numeric(14, 2), nullable=False),
        sa.Column("monto", sa.Numeric(14, 2), nullable=False),
        sa.UniqueConstraint("carga_id", "fila"),
        sa.ForeignKeyConstraint(["empresa_id", "carga_id"], ["cargas.empresa_id", "cargas.id"]),
        sa.ForeignKeyConstraint(
            ["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]
        ),
        sa.ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        sa.CheckConstraint("fila >= 1", name="ck_movimientos_reales_fila"),
        sa.CheckConstraint(
            "debe >= 0 AND haber >= 0", name="ck_movimientos_reales_debe_y_haber"
        ),
        sa.CheckConstraint(
            "monto IN (debe - haber, haber - debe)", name="ck_movimientos_reales_monto"
        ),
    )


def _activar_rls() -> None:
    condicion = f"empresa_id = {EMPRESA_DE_LA_SESION}"
    for tabla in TABLAS_DE_LO_REAL:
        op.execute(f"ALTER TABLE {tabla} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {tabla} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY por_empresa ON {tabla} USING ({condicion}) WITH CHECK ({condicion})"
        )
