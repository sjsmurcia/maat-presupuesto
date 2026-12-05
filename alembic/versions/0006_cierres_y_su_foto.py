"""Los cierres del mes y su foto, que ya no se modifica (21, 46, 82, 97 y 99).

Revision ID: 0006
Revises: 0005
Create Date: 2026-12-04
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0006"
down_revision: str | None = "0005"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_NUEVO = sa.text("gen_random_uuid()")
TABLAS_DEL_CIERRE = ("cierres", "cierres_foto")
# Igual que en la 0001: sin la empresa en la sesión no se ve nada.
EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"
# Los de presupuesto.clasificacion.Destino.
DESTINOS = "'DIRECTO', 'DISTRIBUIDO', 'CENTRALIZADO'"
# Por qué un genérico se quedó con su monto (decisiones 12, 45 y 82).
MOTIVOS = "'SIN_REGLA', 'NO_ALCANZA_PARA_LOS_FIJOS', 'BASE_SIN_VALORES'"
# Una fila por cuenta, área, centro, origen y motivo: un centro recibe la misma cuenta de dos
# genéricos. Con COALESCE, una fila sin centro choca con otra igual (los códigos no son '').
SIN_NULOS = ("COALESCE(centro, '')", "COALESCE(origen, '')", "COALESCE(motivo, '')")
# Sin centro solo va el presupuesto directo, que es del área; lo real siempre cae en un centro.
CENTRO_Y_ORIGEN = (
    "(centro IS NOT NULL AND origen IS NOT NULL) OR "
    "(centro IS NULL AND origen IS NULL AND destino = 'DIRECTO' AND real = 0)"
)


def upgrade() -> None:
    _crear_cierres()
    _crear_cierres_foto()
    _activar_rls()


def downgrade() -> None:
    for tabla in reversed(TABLAS_DEL_CIERRE):
        op.drop_table(tabla)


def _crear_cierres() -> None:
    op.create_table(
        "cierres",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("ejercicio_id", sa.Uuid(), nullable=False),
        sa.Column("mes", sa.SmallInteger(), nullable=False),
        sa.Column("cerrado_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=False),
        sa.Column(
            "cerrado_en", sa.DateTime(timezone=True), nullable=False,
            server_default=sa.text("now()"),
        ),
        sa.UniqueConstraint("ejercicio_id", "mes"),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.CheckConstraint("mes BETWEEN 1 AND 12", name="ck_cierres_mes"),
    )


def _crear_cierres_foto() -> None:
    op.create_table(
        "cierres_foto",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("cierre_id", sa.Uuid(), nullable=False),
        sa.Column("cuenta", sa.String(30), nullable=False),
        sa.Column("area_id", sa.Uuid(), nullable=False),
        sa.Column("centro", sa.String(30), nullable=True),
        sa.Column("origen", sa.String(30), nullable=True),
        sa.Column("destino", sa.String(12), nullable=False),
        sa.Column("motivo", sa.String(30), nullable=True),
        sa.Column("presupuesto", sa.Numeric(14, 2), nullable=False, server_default="0"),
        sa.Column("real", sa.Numeric(14, 2), nullable=False, server_default="0"),
        sa.ForeignKeyConstraint(["empresa_id", "cierre_id"], ["cierres.empresa_id", "cierres.id"]),
        sa.ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        sa.ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
        sa.ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        sa.ForeignKeyConstraint(["empresa_id", "origen"], ["centros.empresa_id", "centros.codigo"]),
        sa.CheckConstraint(f"destino IN ({DESTINOS})", name="ck_cierres_foto_destino"),
        sa.CheckConstraint(
            f"motivo IS NULL OR (destino = 'CENTRALIZADO' AND motivo IN ({MOTIVOS}))",
            name="ck_cierres_foto_motivo",
        ),
        sa.CheckConstraint(CENTRO_Y_ORIGEN, name="ck_cierres_foto_centro"),
    )
    op.create_index(
        "ux_cierres_foto_fila", "cierres_foto",
        ["cierre_id", "cuenta", "area_id", *[sa.text(sql) for sql in SIN_NULOS]], unique=True,
    )


def _activar_rls() -> None:
    condicion = f"empresa_id = {EMPRESA_DE_LA_SESION}"
    for tabla in TABLAS_DEL_CIERRE:
        op.execute(f"ALTER TABLE {tabla} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {tabla} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY por_empresa ON {tabla} USING ({condicion}) WITH CHECK ({condicion})"
        )
