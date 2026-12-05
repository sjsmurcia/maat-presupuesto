"""Las reglas de distribución y las bases, por versiones y separadas por empresa (42 a 44, 78 a 83).

Revision ID: 0005
Revises: 0004
Create Date: 2026-12-04
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "0005"
down_revision: str | None = "0004"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

UUID_NUEVO = sa.text("gen_random_uuid()")
TABLAS_DE_REGLAS_Y_BASES = (
    "bases", "bases_vigencias", "bases_valores",
    "reglas", "reglas_fijos", "reglas_pedazos", "reglas_destinos",
)
# Igual que en la 0001: sin la empresa en la sesión no se ve nada.
EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"
# Un pedazo va entero a un centro o se reparte por una base, toda o algunos destinos (43 y 80).
DESTINO_DEL_PEDAZO = (
    "(centro IS NOT NULL AND base_id IS NULL AND toda_la_base IS NULL) OR "
    "(centro IS NULL AND base_id IS NOT NULL AND toda_la_base IS NOT NULL)"
)


def upgrade() -> None:
    _crear_bases()
    _crear_bases_vigencias()
    _crear_bases_valores()
    _crear_reglas()
    _crear_reglas_fijos()
    _crear_reglas_pedazos()
    _crear_reglas_destinos()
    _activar_rls()


def downgrade() -> None:
    for tabla in reversed(TABLAS_DE_REGLAS_Y_BASES):
        op.drop_table(tabla)


def _columnas_de_la_version() -> list[sa.Column]:
    """Quién y cuándo, y la marca de reemplazada: nada se sobrescribe (decisión 79)."""
    return [
        sa.Column("ejercicio_id", sa.Uuid(), nullable=False),
        sa.Column("mes_desde", sa.SmallInteger(), nullable=False),
        sa.Column("creada_por", sa.Uuid(), sa.ForeignKey("usuarios.id"), nullable=False),
        sa.Column(
            "creada_en", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")
        ),
        sa.Column("reemplazada_en", sa.DateTime(timezone=True), nullable=True),
    ]


def _crear_bases() -> None:
    op.create_table(
        "bases",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), sa.ForeignKey("empresas.id"), nullable=False),
        sa.Column("nombre", sa.String(100), nullable=False),
        sa.UniqueConstraint("empresa_id", "nombre"),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.CheckConstraint("length(trim(nombre)) > 0", name="ck_bases_nombre"),
    )


def _crear_bases_vigencias() -> None:
    op.create_table(
        "bases_vigencias",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("base_id", sa.Uuid(), nullable=False),
        *_columnas_de_la_version(),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(["empresa_id", "base_id"], ["bases.empresa_id", "bases.id"]),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.CheckConstraint("mes_desde BETWEEN 1 AND 12", name="ck_bases_vigencias_mes_desde"),
    )
    op.create_index(
        "ux_bases_vigencias_vigente", "bases_vigencias", ["base_id", "ejercicio_id", "mes_desde"],
        unique=True, postgresql_where=sa.text("reemplazada_en IS NULL"),
    )


def _crear_bases_valores() -> None:
    op.create_table(
        "bases_valores",
        sa.Column("vigencia_id", sa.Uuid(), primary_key=True),
        sa.Column("centro", sa.String(30), primary_key=True),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("valor", sa.Numeric(), nullable=False),
        sa.ForeignKeyConstraint(
            ["empresa_id", "vigencia_id"], ["bases_vigencias.empresa_id", "bases_vigencias.id"]
        ),
        sa.ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        sa.CheckConstraint("valor >= 0", name="ck_bases_valores_valor"),
    )


def _crear_reglas() -> None:
    op.create_table(
        "reglas",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("generico", sa.String(30), nullable=False),
        sa.Column("cuenta", sa.String(30), nullable=False),
        *_columnas_de_la_version(),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        sa.ForeignKeyConstraint(
            ["empresa_id", "generico"], ["centros.empresa_id", "centros.codigo"]
        ),
        sa.ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        sa.CheckConstraint("mes_desde BETWEEN 1 AND 12", name="ck_reglas_mes_desde"),
    )
    op.create_index(
        "ux_reglas_vigente", "reglas", ["ejercicio_id", "generico", "cuenta", "mes_desde"],
        unique=True, postgresql_where=sa.text("reemplazada_en IS NULL"),
    )


def _crear_reglas_fijos() -> None:
    op.create_table(
        "reglas_fijos",
        sa.Column("regla_id", sa.Uuid(), primary_key=True),
        sa.Column("centro", sa.String(30), primary_key=True),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("monto", sa.Numeric(14, 2), nullable=False),
        sa.ForeignKeyConstraint(["empresa_id", "regla_id"], ["reglas.empresa_id", "reglas.id"]),
        sa.ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        sa.CheckConstraint("monto > 0", name="ck_reglas_fijos_monto"),
    )


def _crear_reglas_pedazos() -> None:
    op.create_table(
        "reglas_pedazos",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=UUID_NUEVO),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.Column("regla_id", sa.Uuid(), nullable=False),
        sa.Column("orden", sa.SmallInteger(), nullable=False),
        sa.Column("porcentaje", sa.Numeric(), nullable=False),
        sa.Column("centro", sa.String(30), nullable=True),
        sa.Column("base_id", sa.Uuid(), nullable=True),
        sa.Column("toda_la_base", sa.Boolean(), nullable=True),
        sa.UniqueConstraint("regla_id", "orden"),
        sa.UniqueConstraint("empresa_id", "id"),
        sa.ForeignKeyConstraint(["empresa_id", "regla_id"], ["reglas.empresa_id", "reglas.id"]),
        sa.ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        sa.ForeignKeyConstraint(["empresa_id", "base_id"], ["bases.empresa_id", "bases.id"]),
        sa.CheckConstraint("orden >= 1", name="ck_reglas_pedazos_orden"),
        sa.CheckConstraint(
            "porcentaje > 0 AND porcentaje <= 100", name="ck_reglas_pedazos_porcentaje"
        ),
        sa.CheckConstraint(DESTINO_DEL_PEDAZO, name="ck_reglas_pedazos_destino"),
    )


def _crear_reglas_destinos() -> None:
    op.create_table(
        "reglas_destinos",
        sa.Column("pedazo_id", sa.Uuid(), primary_key=True),
        sa.Column("centro", sa.String(30), primary_key=True),
        sa.Column("empresa_id", sa.Uuid(), nullable=False),
        sa.ForeignKeyConstraint(
            ["empresa_id", "pedazo_id"], ["reglas_pedazos.empresa_id", "reglas_pedazos.id"]
        ),
        sa.ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
    )


def _activar_rls() -> None:
    condicion = f"empresa_id = {EMPRESA_DE_LA_SESION}"
    for tabla in TABLAS_DE_REGLAS_Y_BASES:
        op.execute(f"ALTER TABLE {tabla} ENABLE ROW LEVEL SECURITY")
        op.execute(f"ALTER TABLE {tabla} FORCE ROW LEVEL SECURITY")
        op.execute(
            f"CREATE POLICY por_empresa ON {tabla} USING ({condicion}) WITH CHECK ({condicion})"
        )
