"""El ejercicio 2026 de la Empresa Demo, armado por la API como lo arma el analista (decisión 53).

Crear, aprobar, cargar lo real y cerrar pasan por las mismas rutas y reglas que en producción:
la semilla no escribe SQL que repita la foto del cierre. Todo es ficticio y en lempiras.
"""

import uuid
from collections.abc import Iterator, Mapping, Sequence
from contextlib import contextmanager
from decimal import Decimal
from typing import Any

from fastapi.testclient import TestClient
from sqlalchemy import Connection
from sqlalchemy.orm import Session

from backend.app import app
from backend.auth import usuario_actual
from backend.db.sesion import sesion_de_la_api
from presupuesto.meses import MESES

ANIO = 2026
MESES_CERRADOS = tuple(range(1, 10))
MES_ABIERTO = 10  # octubre, como el lienzo y las pantallas (decisión 130)
MESES_CON_DECIMOS = (6, 12)  # el décimo cuarto mes en junio y el aguinaldo en diciembre
CABECERA_DEL_REAL = "comprobante,fecha,descripcion,cuenta,centro_costo,debe,haber"


def _agregar_decimos(sueldo_del_mes: str) -> list[str]:
    """Los 12 meses de un sueldo, con el doble en los meses de los décimos (decisión 56)."""
    sueldo = Decimal(sueldo_del_mes)
    return [str(sueldo * 2 if mes in MESES_CON_DECIMOS else sueldo) for mes in range(1, MESES + 1)]


# (cuenta, descripción, responsable, genérico, montos): un texto es el total del año, que la API
# reparte parejo en los 12 meses (decisión 56); una lista trae los 12 meses.
LINEAS = (
    ("4101", "Ventas de contado", "VTA", None, "5400000.00"),
    ("6101", "Costo de la mercadería vendida", "VTA", None, "3240000.00"),
    ("5101", "Sueldos y salarios", "ADM", None, _agregar_decimos("185000.00")),
    ("5101", "Sueldos y salarios", "CON", None, _agregar_decimos("96000.00")),
    ("5101", "Sueldos y salarios", "TI", None, _agregar_decimos("110000.00")),
    ("5201", "Energía eléctrica del edificio", "ADM", "CC-1910", "456000.00"),
    ("5202", "Vigilancia del edificio", "ADM", "CC-1910", "336000.00"),
    ("5203", "Alquiler de las oficinas", "ADM", "CC-1910", "1020000.00"),
    ("5204", "Nube y correo compartidos", "TI", "CC-1920", "540000.00"),
)
# (nombre, valor de cada centro): valen desde enero.
BASES = (
    ("Metros cuadrados", {"CC-1000": "120", "CC-1100": "45", "CC-1600": "60", "CC-1990": "25"}),
    ("Usuarios de sistemas", {"CC-1000": "9", "CC-1100": "6", "CC-1600": "12", "CC-1990": "3"}),
)
# (genérico, cuenta, fijos por mes, pedazos): un pedazo nombra un centro o una base. La vigilancia
# no tiene regla: queda en su genérico con su aviso (decisión 12).
REGLAS = (
    ("CC-1910", "5203", {"CC-1990": "15000.00"}, (("40", "CC-1000"), ("60", "Metros cuadrados"))),
    ("CC-1910", "5201", {}, (("100", "Metros cuadrados"),)),
    ("CC-1920", "5204", {}, (("100", "Usuarios de sistemas"),)),
)
BANCOS, PROVEEDORES = ("1101", ""), ("2101", "")
# (descripción, (cuenta, centro) del debe, la del haber, enero a octubre): las contrapartidas son
# de balance y la carga las ignora (decisión 62). La nube sube mes a mes: es el gasto compartido
# que se dispara y que su dueño tiene que explicar.
REAL = (
    ("Ventas del mes", BANCOS, ("4101", "CB-0100"), (
        "331245.60", "344870.15", "470315.80", "452130.40", "468905.25",
        "441276.90", "489310.65", "503842.10", "476519.35", "512688.70",
    )),
    ("Compras de mercadería", ("6101", "CB-0100"), PROVEEDORES, (
        "198747.36", "206922.09", "266480.50", "271278.24", "281343.15",
        "264766.14", "293586.39", "302305.26", "285911.61", "307613.22",
    )),
    ("Planilla de administración", ("5101", "CC-1000"), BANCOS, (
        "184250.00", "185900.00", "183600.00", "185000.00", "186300.00",
        "370000.00", "185000.00", "187450.00", "185000.00", "185000.00",
    )),
    ("Planilla de contabilidad", ("5101", "CC-1100"), BANCOS, (
        "96000.00", "96000.00", "95400.00", "96000.00", "96000.00",
        "192000.00", "96000.00", "96000.00", "97200.00", "96000.00",
    )),
    ("Planilla de tecnología", ("5101", "CC-1600"), BANCOS, (
        "98500.00", "98500.00", "98500.00", "98500.00", "104000.00",
        "208000.00", "110000.00", "110000.00", "110000.00", "110000.00",
    )),
    ("Factura de energía", ("5201", "CC-1910"), PROVEEDORES, (
        "36418.35", "34902.10", "41679.55", "39210.45", "43875.20",
        "47302.65", "49118.90", "46540.30", "42987.15", "40116.85",
    )),
    ("Servicio de vigilancia", ("5202", "CC-1910"), PROVEEDORES, ("28000.00",) * 10),
    ("Alarmas del centro de datos", ("5202", "CC-1600"), PROVEEDORES, (
        None, None, "4600.00", None, None, "4600.00", None, None, "4600.00", None,
    )),
    ("Alquiler de las oficinas", ("5203", "CC-1910"), BANCOS, ("85000.00",) * 10),
    ("Nube y correo", ("5204", "CC-1920"), PROVEEDORES, (
        "44236.80", "46118.45", "58912.30", "61340.75", "63925.40",
        "66218.15", "68904.60", "70133.85", "72480.20", "74215.95",
    )),
)


def sembrar_ejercicio(
    conexion: Connection, empresa_id: uuid.UUID, analista_id: uuid.UUID
) -> None:
    """El ejercicio completo; si ya existe, no se toca, para poder correr la semilla dos veces."""
    with _entrar_como_analista(conexion, empresa_id, analista_id) as cliente:
        if any(ejercicio["anio"] == ANIO for ejercicio in _pedir(cliente, "GET", "ejercicios")):
            return
        _presupuestar(cliente)
        _repartir(cliente)
        for mes in MESES_CERRADOS:
            _cargar_real(cliente, mes)
            _pedir(cliente, "POST", f"ejercicios/{ANIO}/meses/{mes}/cierre")
        _cargar_real(cliente, MES_ABIERTO)


@contextmanager
def _entrar_como_analista(
    conexion: Connection, empresa_id: uuid.UUID, analista_id: uuid.UUID
) -> Iterator[TestClient]:
    """La API en la transacción de la semilla, como el analista y sin pasar por el login.

    Sin login no queda una sesión en la base ni hace falta el secreto del JWT, y los permisos se
    revisan igual. Cada petición va en un savepoint: si algo falla, no queda nada a medias.
    """

    def sesion_de_la_semilla() -> Iterator[Session]:
        with Session(bind=conexion, join_transaction_mode="create_savepoint") as sesion:
            yield sesion

    anteriores = dict(app.dependency_overrides)
    app.dependency_overrides[sesion_de_la_api] = sesion_de_la_semilla
    app.dependency_overrides[usuario_actual] = lambda: analista_id
    try:
        # Con la empresa en la base de la URL, cada ruta se escribe desde la empresa.
        with TestClient(app, base_url=f"https://testserver/api/empresas/{empresa_id}/") as cliente:
            yield cliente
    finally:
        app.dependency_overrides.clear()
        app.dependency_overrides.update(anteriores)


def _pedir(cliente: TestClient, metodo: str, ruta: str, **opciones: Any) -> Any:
    """La respuesta de la API; si la API rechaza algo, la semilla se detiene con su mensaje."""
    respuesta = cliente.request(metodo, ruta, **opciones)
    if respuesta.is_error:
        raise RuntimeError(f"{metodo} {ruta} respondió {respuesta.status_code}: {respuesta.text}")
    return respuesta.json()


def _presupuestar(cliente: TestClient) -> None:
    """Las líneas, los trimestres y la aprobación del presupuesto completo (31 y 60)."""
    areas = {area["codigo"]: area["id"] for area in _pedir(cliente, "GET", "areas")}
    _pedir(cliente, "POST", "ejercicios", json={"anio": ANIO})
    for cuenta, descripcion, area, generico, montos in LINEAS:
        total_o_meses = "total" if isinstance(montos, str) else "montos"
        linea = {
            "cuenta": cuenta, "descripcion": descripcion, "area_id": areas[area],
            "generico": generico, total_o_meses: montos,
        }
        _pedir(cliente, "POST", f"ejercicios/{ANIO}/lineas", json=linea)
    _pedir(cliente, "PUT", f"ejercicios/{ANIO}/periodos", json={"opcion": "TRIMESTRAL"})
    _pedir(cliente, "POST", f"ejercicios/{ANIO}/aprobar")


def _repartir(cliente: TestClient) -> None:
    """Las bases y las reglas de los genéricos, desde enero (decisiones 42 a 44)."""
    bases = {nombre: _crear_base(cliente, nombre, valores) for nombre, valores in BASES}
    for generico, cuenta, fijos, pedazos in REGLAS:
        regla = {
            "generico": generico, "cuenta": cuenta, "mes_desde": 1,
            "fijos": [{"centro": centro, "monto": monto} for centro, monto in fijos.items()],
            "pedazos": [_armar_pedazo(*pedazo, bases) for pedazo in pedazos],
        }
        _pedir(cliente, "POST", f"ejercicios/{ANIO}/reglas", json=regla)


def _crear_base(cliente: TestClient, nombre: str, valores: Mapping[str, str]) -> str:
    base_id = _pedir(cliente, "POST", "bases", json={"nombre": nombre})["id"]
    vigencia = {
        "mes_desde": 1,
        "valores": [{"destino": centro, "valor": valor} for centro, valor in valores.items()],
    }
    _pedir(cliente, "POST", f"ejercicios/{ANIO}/bases/{base_id}/vigencias", json=vigencia)
    return base_id


def _armar_pedazo(porcentaje: str, destino: str, bases: Mapping[str, str]) -> dict[str, Any]:
    """Entero a un centro o por toda una base, según lo que nombre (decisiones 43 y 80)."""
    if destino in bases:
        return {"porcentaje": porcentaje, "base_id": bases[destino], "toda_la_base": True}
    return {"porcentaje": porcentaje, "centro": destino}


def _cargar_real(cliente: TestClient, mes: int) -> None:
    archivo = (f"real-{ANIO}-{mes:02}.csv", _armar_archivo_del_real(mes).encode(), "text/csv")
    _pedir(cliente, "POST", f"ejercicios/{ANIO}/real", files={"archivo": archivo})


def _armar_archivo_del_real(mes: int) -> str:
    """El CSV del mes como sale de la contabilidad: cada asiento con su debe y su haber."""
    filas = [CABECERA_DEL_REAL]
    asientos = [(*asiento, montos[mes - 1]) for *asiento, montos in REAL if montos[mes - 1]]
    for numero, (descripcion, debe, haber, monto) in enumerate(asientos, start=1):
        inicio = f"{ANIO}{mes:02}-{numero:03},{ANIO}-{mes:02}-28,{descripcion}"
        filas += [_escribir_fila(inicio, debe, monto, ""), _escribir_fila(inicio, haber, "", monto)]
    return "\n".join(filas)


def _escribir_fila(inicio: str, cuenta_y_centro: Sequence[str], debe: str, haber: str) -> str:
    """Un lado vacío vale cero, como lo exporta la contabilidad (decisión 75)."""
    cuenta, centro = cuenta_y_centro
    return f"{inicio},{cuenta},{centro},{debe},{haber}"
