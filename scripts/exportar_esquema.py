"""Exporta el esquema real de la base a docs/db-export.json, con el formato del entregable 5.

Uso, desde la raíz del repo y con DATABASE_URL:  python -m scripts.exportar_esquema
Las filas salen de las estadísticas de PostgreSQL (n_live_tup), porque con FORCE ROW LEVEL
SECURITY un count(*) sin la empresa de la sesión ve cero filas.
"""

import json
import os
from collections import defaultdict
from collections.abc import Callable
from datetime import UTC, datetime
from pathlib import Path

from sqlalchemy import Connection, Row, TextClause, create_engine, text

from backend.db.conexion import leer_url_de_la_base

ARCHIVO = Path(__file__).resolve().parents[1] / "docs" / "db-export.json"

# alembic_version es de la herramienta de migraciones, no del modelo.
_TABLAS = text("""
    SELECT c.relname AS tabla, COALESCE(s.n_live_tup, 0) AS filas
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    LEFT JOIN pg_stat_user_tables s ON s.relid = c.oid
    WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p') AND c.relname <> 'alembic_version'
    ORDER BY c.relname
""")
_COLUMNAS = text("""
    SELECT c.relname AS tabla, a.attname AS nombre,
           format_type(a.atttypid, a.atttypmod) AS tipo, NOT a.attnotnull AS nulo,
           COALESCE(a.attnum = ANY (p.conkey), false) AS pk
    FROM pg_attribute a
    JOIN pg_class c ON c.oid = a.attrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    LEFT JOIN pg_constraint p ON p.conrelid = c.oid AND p.contype = 'p'
    WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p') AND a.attnum > 0 AND NOT a.attisdropped
    ORDER BY c.relname, a.attnum
""")
_INDICES = text("""
    SELECT tablename AS tabla, indexname AS nombre
    FROM pg_indexes WHERE schemaname = 'public' ORDER BY indexname
""")
# Una relación por llave foránea: la de dos columnas (empresa e id) sale en una sola entrada.
_RELACIONES = text("""
    SELECT c.relname AS tabla,
           string_agg(a.attname, ', ' ORDER BY par.orden) AS columna,
           string_agg(r.relname || '.' || ra.attname, ', ' ORDER BY par.orden) AS referencia
    FROM pg_constraint k
    JOIN pg_class c ON c.oid = k.conrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_class r ON r.oid = k.confrelid
    CROSS JOIN LATERAL unnest(k.conkey, k.confkey) WITH ORDINALITY AS par(columna, referida, orden)
    JOIN pg_attribute a ON a.attrelid = k.conrelid AND a.attnum = par.columna
    JOIN pg_attribute ra ON ra.attrelid = k.confrelid AND ra.attnum = par.referida
    WHERE n.nspname = 'public' AND k.contype = 'f'
    GROUP BY c.relname, k.conname
    ORDER BY c.relname, k.conname
""")
_POLITICAS = text("""
    SELECT tablename AS tabla, policyname AS nombre
    FROM pg_policies WHERE schemaname = 'public' ORDER BY policyname
""")


def leer_esquema(conexion: Connection, generado_at: datetime) -> dict:
    """El esquema de `public` con el formato del entregable 5: una entrada por tabla."""
    columnas = _agrupar(conexion, _COLUMNAS, _columna)
    indices = _agrupar(conexion, _INDICES, lambda fila: fila.nombre)
    relaciones = _agrupar(conexion, _RELACIONES, _relacion)
    politicas = _agrupar(conexion, _POLITICAS, lambda fila: fila.nombre)
    tablas = [
        {
            "nombre": fila.tabla,
            "filas": fila.filas,
            "columnas": columnas[fila.tabla],
            "indices": indices[fila.tabla],
            "relaciones": relaciones[fila.tabla],
            "politicas_rls": politicas[fila.tabla],
        }
        for fila in conexion.execute(_TABLAS)
    ]
    fecha = generado_at.astimezone(UTC).strftime("%Y-%m-%dT%H:%M:%SZ")
    return {"generado_at": fecha, "motor": "postgres", "tablas": tablas}


def _agrupar(
    conexion: Connection, consulta: TextClause, convertir: Callable[[Row], object]
) -> defaultdict[str, list]:
    grupos: defaultdict[str, list] = defaultdict(list)
    for fila in conexion.execute(consulta):
        grupos[fila.tabla].append(convertir(fila))
    return grupos


def _columna(fila: Row) -> dict:
    # El formato del curso lleva "pk" solo en las columnas de la llave primaria.
    columna: dict = {"nombre": fila.nombre, "tipo": fila.tipo}
    if fila.pk:
        columna["pk"] = True
    return columna | {"nulo": fila.nulo}


def _relacion(fila: Row) -> dict:
    return {"columna": fila.columna, "referencia": fila.referencia}


def resumir(esquema: dict) -> str:
    """Los números que la plataforma pregunta, leídos del mismo export."""
    tablas = esquema["tablas"]
    mas_filas = max(tablas, key=lambda tabla: tabla["filas"])
    return "\n".join([
        f"Tablas: {len(tablas)}",
        f"Relaciones (llaves foráneas): {sum(len(t['relaciones']) for t in tablas)}",
        f"Índices: {sum(len(t['indices']) for t in tablas)}",
        f"Tablas con datos: {sum(1 for t in tablas if t['filas'] > 0)}",
        f"Tablas con políticas RLS: {sum(1 for t in tablas if t['politicas_rls'])}",
        f"Tabla con más filas: {mas_filas['nombre']} ({mas_filas['filas']})",
    ])


def main() -> None:
    motor = create_engine(leer_url_de_la_base(os.environ))
    with motor.connect() as conexion:
        esquema = leer_esquema(conexion, datetime.now(UTC))
    motor.dispose()
    ARCHIVO.write_text(json.dumps(esquema, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Escribí {ARCHIVO.relative_to(ARCHIVO.parents[1])}\n{resumir(esquema)}")


if __name__ == "__main__":
    main()
