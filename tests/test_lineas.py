"""Las reglas de una línea de detalle que comparten la captura a mano y la importación."""

import pytest

from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import Naturaleza
from presupuesto.lineas import validar_generico
from presupuesto.real import CuentaDelCatalogo

GASTO = CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=True, esta_activa=True)
COSTO = CuentaDelCatalogo(Naturaleza.COSTO, es_detalle=True, esta_activa=True)
INGRESO = CuentaDelCatalogo(Naturaleza.INGRESO, es_detalle=True, esta_activa=True)
ACTIVOS = {"CC-1920": TipoCeco.GENERICO, "CC-1600": TipoCeco.ESPECIFICO}


@pytest.mark.parametrize(
    ("cuenta", "generico"), [(GASTO, "CC-1920"), (COSTO, "CC-1920"), (GASTO, None), (INGRESO, None)]
)
def test_validar_generico_de_un_gasto_compartido_o_sin_generico_no_lanza(
    cuenta: CuentaDelCatalogo, generico: str | None
) -> None:
    # Act / Assert: no lanza (decisión 29)
    validar_generico("5201", cuenta, generico, ACTIVOS)


def test_validar_generico_en_un_ingreso_lanza_error() -> None:
    # Act / Assert: los ingresos no se reparten (decisión 85)
    with pytest.raises(ValueError, match="La cuenta 4101 no se reparte"):
        validar_generico("4101", INGRESO, "CC-1920", ACTIVOS)


@pytest.mark.parametrize("generico", ["CC-1600", "CC-9999"])  # específico, e inactivo o no existe
def test_validar_generico_que_no_es_un_generico_activo_lanza_error(generico: str) -> None:
    # Act / Assert (decisiones 74 y 86)
    with pytest.raises(ValueError, match=f"El centro {generico} no es un genérico activo"):
        validar_generico("5201", GASTO, generico, ACTIVOS)
