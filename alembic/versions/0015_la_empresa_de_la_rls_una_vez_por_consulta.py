"""La RLS calcula la empresa de la sesión una vez por consulta, no en cada fila (24).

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

EMPRESA_DE_LA_SESION = "NULLIF(current_setting('app.empresa_id', true), '')::uuid"
# Dentro de un SELECT, Postgres la calcula una vez (un InitPlan) y la puede usar en un
# índice; suelta, la vuelve a calcular en cada fila que lee. Se filtran las mismas filas.
UNA_VEZ_POR_CONSULTA = f"(SELECT {EMPRESA_DE_LA_SESION})"
COLUMNA_DE_LA_EMPRESA = {"empresas": "id"} | {
    tabla: "empresa_id"
    for tabla in (
        "areas", "cuentas", "centros",
        "ejercicios", "lineas", "montos", "periodos", "cargas", "movimientos_reales",
        "bases", "bases_vigencias", "bases_valores",
        "reglas", "reglas_fijos", "reglas_pedazos", "reglas_destinos",
        "cierres", "cierres_foto", "ajustes", "ajustes_movimientos",
    )
}


def upgrade() -> None:
    _cambiar_las_politicas(UNA_VEZ_POR_CONSULTA)


def downgrade() -> None:
    _cambiar_las_politicas(EMPRESA_DE_LA_SESION)


def _cambiar_las_politicas(empresa: str) -> None:
    for tabla, columna in COLUMNA_DE_LA_EMPRESA.items():
        condicion = f"{columna} = {empresa}"
        op.execute(
            f"ALTER POLICY por_empresa ON {tabla} USING ({condicion}) WITH CHECK ({condicion})"
        )
    # Los roles del sistema van sin empresa y los ven todas (0011).
    propio = f"empresa_id = {empresa}"
    op.execute(
        f"ALTER POLICY por_empresa ON roles USING (empresa_id IS NULL OR {propio})"
        f" WITH CHECK ({propio})"
    )
