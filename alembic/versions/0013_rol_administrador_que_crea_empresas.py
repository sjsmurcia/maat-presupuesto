"""El rol del sistema Administrador, con el permiso que crea empresas (decisión 135).

Revision ID: 0013
Revises: 0012
Create Date: 2026-12-08
"""

from collections.abc import Sequence

from alembic import op

revision: str = "0013"
down_revision: str | None = "0012"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

PERMISO = "empresas.crear"
ROL = "administrador"
DEL_SISTEMA = "empresa_id IS NULL"
# Un rol propio no repite el código de uno del sistema (0012), y ahora son tres.
CODIGO_PROPIO = {
    "antes": "empresa_id IS NULL OR codigo NOT IN ('analista', 'responsable')",
    "ahora": "empresa_id IS NULL OR codigo NOT IN ('analista', 'responsable', 'administrador')",
}


def upgrade() -> None:
    _reemplazar_el_check(CODIGO_PROPIO["ahora"])
    op.execute(f"INSERT INTO permisos (codigo, nombre) VALUES ('{PERMISO}', 'Crear empresas')")
    # La RLS de los roles (0011) solo deja escribir los de la empresa de la sesión, y uno del
    # sistema va sin empresa: sin FORCE, el dueño de la tabla, que corre la migración, sí entra.
    op.execute("ALTER TABLE roles NO FORCE ROW LEVEL SECURITY")
    op.execute(
        "INSERT INTO roles (codigo, nombre, es_sistema, por_areas)"
        f" VALUES ('{ROL}', 'Administrador', true, false)"
    )
    op.execute("ALTER TABLE roles FORCE ROW LEVEL SECURITY")
    # Los del analista, como estén hoy, más el que crea empresas.
    op.execute(
        "INSERT INTO roles_permisos (rol_id, permiso_id)"
        " SELECT a.id, rp.permiso_id FROM roles a CROSS JOIN roles r"
        " JOIN roles_permisos rp ON rp.rol_id = r.id"
        f" WHERE a.codigo = '{ROL}' AND a.{DEL_SISTEMA}"
        f" AND r.codigo = 'analista' AND r.{DEL_SISTEMA}"
        " UNION ALL SELECT a.id, p.id FROM roles a CROSS JOIN permisos p"
        f" WHERE a.codigo = '{ROL}' AND a.{DEL_SISTEMA} AND p.codigo = '{PERMISO}'"
    )


def downgrade() -> None:
    # Quien era administrador vuelve a analista, que tiene lo mismo menos crear empresas.
    op.execute(
        "UPDATE accesos SET rol_id ="
        f" (SELECT id FROM roles WHERE codigo = 'analista' AND {DEL_SISTEMA})"
        f" WHERE rol_id = (SELECT id FROM roles WHERE codigo = '{ROL}' AND {DEL_SISTEMA})"
    )
    op.execute(
        "DELETE FROM roles_permisos WHERE rol_id IN"
        f" (SELECT id FROM roles WHERE codigo = '{ROL}' AND {DEL_SISTEMA})"
        f" OR permiso_id IN (SELECT id FROM permisos WHERE codigo = '{PERMISO}')"
    )
    op.execute(f"DELETE FROM roles WHERE codigo = '{ROL}' AND {DEL_SISTEMA}")
    op.execute(f"DELETE FROM permisos WHERE codigo = '{PERMISO}'")
    _reemplazar_el_check(CODIGO_PROPIO["antes"])


def _reemplazar_el_check(condicion: str) -> None:
    op.drop_constraint("ck_roles_codigo_propio", "roles", type_="check")
    op.create_check_constraint("ck_roles_codigo_propio", "roles", condicion)
