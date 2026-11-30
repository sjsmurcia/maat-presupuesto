"""Ejercicios, líneas de detalle, montos por mes y períodos, separados por empresa (55 a 57).

Revision ID: 0003
Revises: 0002
Create Date: 2026-11-29
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0003"
down_revision: str | None = "0002"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_NUEVO = sa.text("gen_random_uuid()")
TABLAS_DEL_PRESUPUESTO = ("ejercicios", "lineas", "montos", "periodos")
# Igual que en la 0001: sin la empresa en la sesión no se ve nada.
EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"


def upgrade() -> None:
    _crear_ejercicios()
    _crear_lineas()
    _crear_montos()
    _crear_periodos()
    _activar_rls()


def downgrade() -> None:
    for tabla in reversed(TABLAS_DEL_PRESUPUESTO):
        op.drop_table(tabla)


def _crear_ejercicios() -> None:
    op.create_table(
        "ejercicios",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), sa.ForeignKey("empresas.id"), nullable=False),
        sa.Column("anio", sa.SmallInteger(), nullable=False),
        sa.Column("estado", sa.String(10), nullable=False, server_default="BORRADOR"),
        sa.Column("aprobado_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=True),
        sa.Column("aprobado_en", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "ultimo_mes_cerrado", sa.SmallInteger(), nullable=False, server_default=sa.text("0")
        ),
        sa.UniqueConstraint("empresa_id", "anio"),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.CheckConstraint("anio BETWEEN 2000 AND 2100", name="ck_ejercicios_anio"),
        sa.CheckConstraint("estado IN ('BORRADOR', 'APROBADO')", name="ck_ejercicios_estado"),
        sa.CheckConstraint(
            "(estado = 'APROBADO') = (aprobado_en IS NOT NULL)", name="ck_ejercicios_aprobacion"
        ),
        sa.CheckConstraint(
            "ultimo_mes_cerrado BETWEEN 0 AND 12", name="ck_ejercicios_ultimo_mes_cerrado"
        ),
    )


def _crear_lineas() -> None:
    op.create_table(
        "lineas",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("ejercicio_id", sa.Uuid(), nullable=False),
        sa.Column("cuenta", sa.String(30), nullable=False),
        sa.Column("descripcion", sa.String(200), nullable=False),
        sa.Column("area_id", sa.Uuid(), nullable=False),
        sa.Column("generico", sa.String(30), nullable=True),
        sa.UniqueConstraint("ejercicio_id", "cuenta", "descripcion", "area_id"),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.ForeignKeyConstraint(
            ["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]
        ),
        sa.ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
        sa.ForeignKeyConstraint(
            ["empresa_id", "generico"], ["centros.empresa_id", "centros.codigo"]
        ),
        sa.CheckConstraint("length(trim(descripcion)) > 0", name="ck_lineas_descripcion"),
    )


def _crear_montos() -> None:
    op.create_table(
        "montos",
        sa.Column("linea_id", sa.Uuid(), primary_key=True),
        sa.Column("mes", sa.SmallInteger(), primary_key=True),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("monto", sa.Numeric(14, 2), nullable=False),
        sa.ForeignKeyConstraint(["empresa_id", "linea_id"], ["lineas.empresa_id", "lineas.id"]),
        sa.CheckConstraint("mes BETWEEN 1 AND 12", name="ck_montos_mes"),
    )


def _crear_periodos() -> None:
    op.create_table(
        "periodos",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("ejercicio_id", sa.Uuid(), nullable=False),
        sa.Column("mes_desde", sa.SmallInteger(), nullable=False),
        sa.Column("mes_hasta", sa.SmallInteger(), nullable=False),
        sa.UniqueConstraint("ejercicio_id", "mes_desde"),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.CheckConstraint(
            "1 <= mes_desde AND mes_desde <= mes_hasta AND mes_hasta <= 12",
            name="ck_periodos_meses",
        ),
    )


def _activar_rls() -> None:
    condicion = f"empresa_id = {EMPRESA_DE_LA_SESION}"
    for tabla in TABLAS_DEL_PRESUPUESTO:
        op.execute(f"ALTER TABLE {tabla} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {tabla} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY por_empresa ON {tabla} USING ({condicion}) WITH CHECK ({condicion})"
        )
