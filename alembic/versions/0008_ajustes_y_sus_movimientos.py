"""Los ajustes del presupuesto aprobado y sus movimientos, con su aprobación (32 y 114 a 117).

Revision ID: 0008
Revises: 0007
Create Date: 2026-12-05
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0008"
down_revision: str | None = "0007"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_NUEVO = sa.text("gen_random_uuid()")
TABLAS_DE_LOS_AJUSTES = ("ajustes", "ajustes_movimientos")
# Igual que en la 0001: sin la empresa en la sesión no se ve nada.
EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"
# Los de presupuesto.ajustes.
TIPOS = "'TRASLADO', 'AUMENTO', 'REBAJA'"
ESTADOS = "'PENDIENTE', 'APROBADO', 'RECHAZADO'"
# Quién lo aprobó o lo rechazó, y cuándo, va con su estado; el rechazo lleva su motivo (116).
APROBADO = (
    "(estado = 'APROBADO') = (aprobado_por IS NOT NULL)"
    " AND (aprobado_por IS NULL) = (aprobado_en IS NULL)"
)
RECHAZADO = (
    "(estado = 'RECHAZADO') = (rechazado_por IS NOT NULL)"
    " AND (rechazado_por IS NULL) = (rechazado_en IS NULL)"
    " AND (rechazado_por IS NULL) = (motivo_del_rechazo IS NULL)"
)
# Lo aprueba o lo rechaza otro usuario: cuatro ojos (decisión 116).
CUATRO_OJOS = "registrado_por <> aprobado_por AND registrado_por <> rechazado_por"
FK_DE_LA_LINEA = "lineas_empresa_id_creada_por_ajuste_id_fkey"


def upgrade() -> None:
    _crear_ajustes()
    _crear_ajustes_movimientos()
    _marcar_las_lineas_creadas_por_un_ajuste()
    _activar_rls()


def downgrade() -> None:
    op.drop_constraint(FK_DE_LA_LINEA, "lineas", type_="foreignkey")
    op.drop_column("lineas", "creada_por_ajuste_id")
    for tabla in reversed(TABLAS_DE_LOS_AJUSTES):
        op.drop_table(tabla)


def _crear_ajustes() -> None:
    op.create_table(
        "ajustes",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("ejercicio_id", sa.Uuid(), nullable=False),
        sa.Column("tipo", sa.String(10), nullable=False),
        sa.Column("estado", sa.String(10), nullable=False, server_default="PENDIENTE"),
        sa.Column("motivo", sa.String(500), nullable=False),
        sa.Column("registrado_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=False),
        sa.Column(
            "registrado_en", sa.DateTime(timezone=True), nullable=False,
            server_default=sa.text("now()"),
        ),
        sa.Column("aprobado_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=True),
        sa.Column("aprobado_en", sa.DateTime(timezone=True), nullable=True),
        sa.Column("rechazado_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=True),
        sa.Column("rechazado_en", sa.DateTime(timezone=True), nullable=True),
        sa.Column("motivo_del_rechazo", sa.String(500), nullable=True),
        sa.Column("anula_id", sa.Uuid(), nullable=True),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.ForeignKeyConstraint(["empresa_id", "anula_id"], ["ajustes.empresa_id", "ajustes.id"]),
        sa.CheckConstraint(f"tipo IN ({TIPOS})", name="ck_ajustes_tipo"),
        sa.CheckConstraint(f"estado IN ({ESTADOS})", name="ck_ajustes_estado"),
        sa.CheckConstraint("length(trim(motivo)) > 0", name="ck_ajustes_motivo"),
        sa.CheckConstraint(
            "length(trim(motivo_del_rechazo)) > 0", name="ck_ajustes_motivo_del_rechazo"
        ),
        sa.CheckConstraint(APROBADO, name="ck_ajustes_aprobado"),
        sa.CheckConstraint(RECHAZADO, name="ck_ajustes_rechazado"),
        sa.CheckConstraint(CUATRO_OJOS, name="ck_ajustes_cuatro_ojos"),
        sa.CheckConstraint("anula_id <> id", name="ck_ajustes_anula"),
    )
    # Un ajuste se anula una vez (decisión 115); si su anulación se rechaza, se puede otra.
    op.create_index(
        "ux_ajustes_anulacion", "ajustes", ["anula_id"], unique=True,
        postgresql_where=sa.text("estado <> 'RECHAZADO'"),
    )


def _crear_ajustes_movimientos() -> None:
    op.create_table(
        "ajustes_movimientos",
        sa.Column("ajuste_id", sa.Uuid(), primary_key=True),
        sa.Column("orden", sa.SmallInteger(), primary_key=True),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("linea_id", sa.Uuid(), nullable=False),
        sa.Column("mes", sa.SmallInteger(), nullable=False),
        sa.Column("monto", sa.Numeric(14, 2), nullable=False),
        sa.ForeignKeyConstraint(["empresa_id", "ajuste_id"], ["ajustes.empresa_id", "ajustes.id"]),
        sa.ForeignKeyConstraint(["empresa_id", "linea_id"], ["lineas.empresa_id", "lineas.id"]),
        sa.CheckConstraint("orden >= 1", name="ck_ajustes_movimientos_orden"),
        sa.CheckConstraint("mes BETWEEN 1 AND 12", name="ck_ajustes_movimientos_mes"),
    )


def _marcar_las_lineas_creadas_por_un_ajuste() -> None:
    """Una línea creada por un ajuste tiene su original en cero (decisión 114)."""
    op.add_column("lineas", sa.Column("creada_por_ajuste_id", sa.Uuid(), nullable=True))
    op.create_foreign_key(
        FK_DE_LA_LINEA, "lineas", "ajustes",
        ["empresa_id", "creada_por_ajuste_id"], ["empresa_id", "id"],
    )


def _activar_rls() -> None:
    condicion = f"empresa_id = {EMPRESA_DE_LA_SESION}"
    for tabla in TABLAS_DE_LOS_AJUSTES:
        op.execute(f"ALTER TABLE {tabla} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {tabla} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY por_empresa ON {tabla} USING ({condicion}) WITH CHECK ({condicion})"
        )
