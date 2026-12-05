import ast
from pathlib import Path

import pytest

DOMINIO = Path(__file__).resolve().parents[1] / "presupuesto"

# El borde de la decisión 88: FastAPI, la base, HTTP y la API misma.
_DEL_BORDE = frozenset(
    {
        "fastapi",
        "starlette",
        "sqlalchemy",
        "alembic",
        "psycopg",
        "http",
        "httpx",
        "urllib",
        "requests",
        "backend",
    }
)


def _paquetes_importados(codigo: str) -> set[str]:
    nombres: set[str] = set()
    for nodo in ast.walk(ast.parse(codigo)):
        if isinstance(nodo, ast.Import):
            nombres.update(alias.name for alias in nodo.names)
        elif isinstance(nodo, ast.ImportFrom) and nodo.level == 0:
            nombres.add(nodo.module)
    return {nombre.split(".")[0] for nombre in nombres}


@pytest.mark.parametrize(
    ("codigo", "esperado"),
    [
        ("from fastapi import HTTPException", {"fastapi"}),
        ("import sqlalchemy.orm", {"sqlalchemy"}),
        ("def f():\n    import httpx", {"httpx"}),
        ("from decimal import Decimal", {"decimal"}),
        ("from . import cuentas", set()),
    ],
)
def test_paquetes_importados_de_un_codigo_devuelve_el_paquete_de_arriba(
    codigo: str, esperado: set[str]
) -> None:
    # Act
    paquetes = _paquetes_importados(codigo)

    # Assert
    assert paquetes == esperado


@pytest.mark.parametrize(
    "modulo", sorted(DOMINIO.rglob("*.py")), ids=lambda ruta: ruta.name
)
def test_modulo_del_dominio_al_importar_no_trae_nada_del_borde(modulo: Path) -> None:
    # Arrange
    codigo = modulo.read_text(encoding="utf-8")

    # Act
    del_borde = _paquetes_importados(codigo) & _DEL_BORDE

    # Assert
    assert del_borde == set()
