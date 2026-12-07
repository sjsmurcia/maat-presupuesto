"""El export del esquema (entregable 5) sale de la base migrada, con el formato que pide el curso."""

from datetime import UTC, datetime

import pytest
from sqlalchemy import Engine

from scripts.exportar_esquema import leer_esquema, resumir

GENERADO = datetime(2026, 12, 6, 15, 30, tzinfo=UTC)


@pytest.fixture
def esquema(motor: Engine) -> dict:
    with motor.connect() as conexion:
        return leer_esquema(conexion, GENERADO)


def _tabla(esquema: dict, nombre: str) -> dict:
    return next(tabla for tabla in esquema["tablas"] if tabla["nombre"] == nombre)


def test_leer_esquema_con_su_fecha_la_escribe_en_utc_con_z(esquema):
    assert (esquema["generado_at"], esquema["motor"]) == ("2026-12-06T15:30:00Z", "postgres")


def test_leer_esquema_en_cada_tabla_marca_su_llave_primaria(esquema):
    sin_llave = [
        tabla["nombre"]
        for tabla in esquema["tablas"]
        if not any(columna.get("pk") for columna in tabla["columnas"])
    ]

    assert sin_llave == []


def test_leer_esquema_deja_fuera_la_tabla_de_alembic(esquema):
    assert "alembic_version" not in [tabla["nombre"] for tabla in esquema["tablas"]]


def test_leer_esquema_describe_cada_columna_con_su_tipo_y_si_acepta_nulos(esquema):
    columnas = _tabla(esquema, "areas")["columnas"]

    assert columnas[:3] == [
        {"nombre": "id", "tipo": "uuid", "pk": True, "nulo": False},
        {"nombre": "empresa_id", "tipo": "uuid", "nulo": False},
        {"nombre": "codigo", "tipo": "character varying(30)", "nulo": False},
    ]


def test_leer_esquema_da_una_relacion_por_llave_foranea_aunque_tenga_dos_columnas(esquema):
    relaciones = _tabla(esquema, "areas")["relaciones"]

    assert sorted(relaciones, key=lambda relacion: relacion["columna"]) == [
        {"columna": "empresa_id", "referencia": "empresas.id"},
        {"columna": "empresa_id, area_superior_id", "referencia": "areas.empresa_id, areas.id"},
    ]


def test_leer_esquema_trae_los_indices_de_la_tabla(esquema):
    assert "ix_cuentas_empresa_id_codigo_superior" in _tabla(esquema, "cuentas")["indices"]


def test_leer_esquema_trae_las_politicas_rls_de_la_tabla(esquema):
    assert _tabla(esquema, "areas")["politicas_rls"] == ["por_empresa"]


def test_resumir_da_los_numeros_que_pregunta_la_plataforma():
    esquema = {
        "tablas": [
            {"nombre": "empresas", "filas": 1, "indices": ["empresas_pkey"], "relaciones": [],
             "politicas_rls": ["por_usuario"]},
            {"nombre": "areas", "filas": 5, "indices": ["areas_pkey", "ix_areas"],
             "relaciones": [{"columna": "empresa_id", "referencia": "empresas.id"}],
             "politicas_rls": ["por_empresa"]},
            {"nombre": "cargas", "filas": 0, "indices": [], "relaciones": [], "politicas_rls": []},
        ]
    }

    assert resumir(esquema).splitlines() == [
        "Tablas: 3",
        "Relaciones (llaves foráneas): 1",
        "Índices: 3",
        "Tablas con datos: 2",
        "Tablas con políticas RLS: 2",
        "Tabla con más filas: areas (5)",
    ]
