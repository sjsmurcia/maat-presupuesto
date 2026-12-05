"""Las filas de la plantilla de cuentas (decisiones 34, 39, 70, 120 y 122)."""

import pytest

from presupuesto.catalogos import FilaDeCuenta, buscar_errores_de_cuentas
from presupuesto.cuentas import Naturaleza
from presupuesto.real import CuentaDelCatalogo, ErrorDeFila

CUENTAS_EXISTENTES = {
    "1": CuentaDelCatalogo(Naturaleza.ACTIVO, es_detalle=False, esta_activa=True),
    "5": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=False, esta_activa=True),
    "5101": CuentaDelCatalogo(Naturaleza.GASTO, es_detalle=True, esta_activa=True),
    "7": CuentaDelCatalogo(Naturaleza.COSTO, es_detalle=False, esta_activa=False),
}


def _cuenta(
    numero: int, codigo: str, superior: str | None = None, naturaleza: str = "GASTO",
    es_detalle: bool = True,
) -> FilaDeCuenta:
    return FilaDeCuenta(numero, codigo, f"Cuenta {codigo}", superior, naturaleza, es_detalle)


def _grupo(numero: int, codigo: str, superior: str | None = None) -> FilaDeCuenta:
    return _cuenta(numero, codigo, superior, es_detalle=False)


def _cuentas(*filas: FilaDeCuenta) -> tuple[ErrorDeFila, ...]:
    return buscar_errores_de_cuentas(list(filas), CUENTAS_EXISTENTES)


def _unico_error(errores: tuple[ErrorDeFila, ...]) -> tuple[int, str]:
    assert len(errores) == 1
    return errores[0].fila, errores[0].mensaje


def test_buscar_errores_de_cuentas_sin_problemas_no_da_ninguno() -> None:
    # Act: de grupo y de detalle, bajo una que ya existe o una del archivo, en cualquier orden
    errores = _cuentas(
        _cuenta(2, "4101", superior="4", naturaleza="INGRESO"),
        _cuenta(3, "4", naturaleza="INGRESO", es_detalle=False),
        _cuenta(4, "5201", superior="5"),
        _cuenta(5, "1101", superior="1", naturaleza="ACTIVO"),
        _cuenta(6, "9101", naturaleza="PASIVO"),
    )
    # Assert
    assert errores == ()


@pytest.mark.parametrize(
    "naturaleza", ["ACTIVO", "PASIVO", "PATRIMONIO", "INGRESO", "COSTO", "GASTO"]
)
def test_buscar_errores_de_cuentas_acepta_las_seis_naturalezas(naturaleza: str) -> None:
    assert _cuentas(_cuenta(2, "9101", naturaleza=naturaleza)) == ()


@pytest.mark.parametrize("naturaleza", ["GASTOS", "gasto", "RESULTADO", ""])
def test_buscar_errores_de_cuentas_una_naturaleza_que_no_existe_es_error(naturaleza: str) -> None:
    # Act
    errores = _cuentas(_cuenta(2, "5201", naturaleza=naturaleza))
    # Assert: son las del catálogo, como las guarda la base
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert f"naturaleza «{naturaleza}» no existe" in mensaje


@pytest.mark.parametrize(
    ("filas", "subcadena"),
    [
        ([_cuenta(2, "5201"), _cuenta(3, "5201")], "5201 está repetida"),
        ([_cuenta(2, "5201"), _cuenta(3, "5101")], "5101 ya existe"),
        # la fila 3 no cambia a la 5 que ya existe: la 5201 sigue colgando de un gasto de grupo
        ([_cuenta(2, "5201", superior="5"), _cuenta(3, "5", naturaleza="INGRESO")], "5 ya existe"),
        # una inactiva sigue ocupando su código
        ([_cuenta(2, "5201"), _cuenta(3, "7", naturaleza="COSTO")], "7 ya existe"),
    ],
)
def test_buscar_errores_de_cuentas_un_codigo_repetido_es_error(
    filas: list[FilaDeCuenta], subcadena: str
) -> None:
    # Act: el código no se repite, porque lo real y las líneas lo amarran (decisión 70)
    errores = _cuentas(*filas)
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 3
    assert subcadena in mensaje


def test_buscar_errores_de_cuentas_una_cuenta_superior_que_no_existe_es_error() -> None:
    # Act
    errores = _cuentas(_cuenta(2, "6101", superior="6", naturaleza="COSTO"))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert "superior 6 no existe" in mensaje


def test_buscar_errores_de_cuentas_bajo_una_cuenta_inactiva_es_error() -> None:
    # Act: lo inactivo no recibe nada nuevo (decisión 120)
    errores = _cuentas(_cuenta(2, "7101", superior="7", naturaleza="COSTO"))
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == 2
    assert "La cuenta superior 7 está inactiva" in mensaje


@pytest.mark.parametrize(
    ("filas", "en_el_ciclo"),
    [
        ([_grupo(2, "52", superior="52")], [2]),
        ([_grupo(2, "52", superior="520"), _grupo(3, "520", superior="52")], [2, 3]),
        ([_cuenta(2, "5201", superior="52"), _grupo(3, "52", superior="520"),
          _grupo(4, "520", superior="52")], [3, 4]),
    ],
)
def test_buscar_errores_de_cuentas_un_ciclo_de_superiores_es_error_de_cada_cuenta_del_ciclo(
    filas: list[FilaDeCuenta], en_el_ciclo: list[int]
) -> None:
    # Act
    errores = _cuentas(*filas)
    # Assert
    assert [error.fila for error in errores] == en_el_ciclo
    assert all("ciclo" in error.mensaje for error in errores)


@pytest.mark.parametrize(
    ("filas", "subcadena"),
    [
        ([_cuenta(2, "510101", superior="5101")], "superior 5101 es de detalle"),
        ([_cuenta(2, "52"), _cuenta(3, "5201", superior="52")], "superior 52 es de detalle"),
    ],
)
def test_buscar_errores_de_cuentas_bajo_una_cuenta_de_detalle_es_error(
    filas: list[FilaDeCuenta], subcadena: str
) -> None:
    # Act: una de detalle recibe montos y no tiene cuentas debajo (decisión 122)
    errores = _cuentas(*filas)
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == filas[-1].numero
    assert subcadena in mensaje


@pytest.mark.parametrize(
    ("filas", "subcadena"),
    [
        ([_cuenta(2, "1901", superior="1")], "superior 1 es de ACTIVO, no de GASTO"),
        ([_cuenta(2, "4", naturaleza="INGRESO", es_detalle=False),
          _cuenta(3, "4901", superior="4", naturaleza="COSTO")],
         "superior 4 es de INGRESO, no de COSTO"),
    ],
)
def test_buscar_errores_de_cuentas_bajo_una_cuenta_de_otra_naturaleza_es_error(
    filas: list[FilaDeCuenta], subcadena: str
) -> None:
    # Act: un gasto nunca cuelga de un activo, y los totales no se mezclan (decisiones 107 y 122)
    errores = _cuentas(*filas)
    # Assert
    fila, mensaje = _unico_error(errores)
    assert fila == filas[-1].numero
    assert subcadena in mensaje


def test_buscar_errores_de_cuentas_da_uno_por_fila_en_el_orden_del_archivo() -> None:
    # Act: la fila 2 ya existe y su naturaleza no existe; la 4, además, cuelga de un activo
    errores = _cuentas(
        _cuenta(2, "5101", naturaleza="OTRA"), _cuenta(3, "5201"),
        _cuenta(4, "5202", superior="1", naturaleza="OTRA"),
    )
    # Assert: el de la fila 2 es el del código y el de la 4, el de su propia naturaleza
    assert [error.fila for error in errores] == [2, 4]
    assert "5101 ya existe" in errores[0].mensaje
    assert "naturaleza «OTRA» no existe" in errores[1].mensaje
