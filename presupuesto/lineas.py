"""Las reglas de una línea de detalle que comparten la captura a mano y la importación."""

from collections.abc import Mapping

from presupuesto.clasificacion import TipoCeco
from presupuesto.cuentas import se_reparte
from presupuesto.real import CuentaDelCatalogo


def validar_generico(
    codigo: str, cuenta: CuentaDelCatalogo, generico: str | None, centros: Mapping[str, TipoCeco]
) -> None:
    """Lanza ValueError si la línea lleva un genérico que no le toca (decisiones 29, 85 y 86).

    `centros` trae solo los activos: uno inactivo cae igual que uno que no existe (74).
    """
    if generico is None:
        return
    if not se_reparte(cuenta.naturaleza, cuenta.es_detalle, cuenta.esta_activa):
        raise ValueError(f"La cuenta {codigo} no se reparte: su línea no lleva genérico")
    if centros.get(generico) != TipoCeco.GENERICO:
        raise ValueError(f"El centro {generico} no es un genérico activo de esta empresa")
