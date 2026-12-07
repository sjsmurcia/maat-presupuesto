"""Reinicia el ejercicio de la Empresa Demo: lo borra y lo vuelve a sembrar (decisión 53).

Uso, desde la raíz del repo y con DATABASE_URL:  python -m scripts.reiniciar_demo
Deja la demo como la deja la semilla después de mostrarla en vivo, o cuando cambia el ejercicio
de la semilla, que no toca uno que ya existe. Los usuarios, sus contraseñas y el catálogo quedan
como están. Fuera de desarrollo pide el mismo permiso explícito que la semilla.
"""

import os
import sys
from collections.abc import Mapping

from sqlalchemy import Connection, create_engine, text

from backend.db.conexion import leer_url_de_la_base
from scripts.ejercicio_demo import ANIO, MES_ABIERTO, sembrar_ejercicio
from scripts.semilla_demo import (
    ANALISTA,
    EMPRESA_DEMO,
    SALIDA_ABORTADA,
    SemillaAbortada,
    verificar_entorno,
)

# Las hijas antes que sus madres, para que ninguna llave foránea quede colgando.
TABLAS_DEL_EJERCICIO = (
    "ajustes_movimientos", "montos", "lineas", "ajustes",
    "cierres_foto", "cierres",
    "reglas_destinos", "reglas_fijos", "reglas_pedazos", "reglas",
    "bases_valores", "bases_vigencias", "bases",
    "movimientos_reales", "cargas", "periodos", "ejercicios",
)


def reiniciar_ejercicio(conexion: Connection) -> None:
    """Borra todo el ejercicio de la Empresa Demo y lo vuelve a armar con la semilla."""
    e = {"e": EMPRESA_DEMO}
    analista = conexion.scalar(text("SELECT id FROM usuarios WHERE email = :m"), {"m": ANALISTA})
    if analista is None:
        raise SemillaAbortada(f"no existe {ANALISTA}: corre primero la semilla")
    # Con FORCE ROW LEVEL SECURITY también el dueño de las tablas dice su empresa.
    conexion.execute(text("SELECT set_config('app.empresa_id', CAST(:e AS text), true)"), e)
    for tabla in TABLAS_DEL_EJERCICIO:
        conexion.execute(text(f"DELETE FROM {tabla} WHERE empresa_id = :e"), e)  # noqa: S608
    sembrar_ejercicio(conexion, EMPRESA_DEMO, analista)


def main(variables: Mapping[str, str] | None = None) -> None:
    variables = os.environ if variables is None else variables
    try:
        verificar_entorno(variables.get("MP_ENTORNO", "dev"), variables)
        motor = create_engine(leer_url_de_la_base(variables))
        with motor.begin() as conexion:
            reiniciar_ejercicio(conexion)
        motor.dispose()
    except SemillaAbortada as error:
        print(f"ABORTADO: {error}")
        sys.exit(SALIDA_ABORTADA)
    print(f"Ejercicio {ANIO} de la Empresa Demo reiniciado, con el mes {MES_ABIERTO} abierto")


if __name__ == "__main__":
    main()
