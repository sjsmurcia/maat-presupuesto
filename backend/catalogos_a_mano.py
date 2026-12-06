"""Las áreas y los centros a mano después del archivo: agregar y cambiar (decisiones 39 y 125)."""

import uuid
from collections.abc import Mapping, Sequence
from typing import Annotated, Any

from fastapi import APIRouter
from pydantic import BaseModel, StringConstraints
from sqlalchemy import select
from sqlalchemy.orm import Session

from backend.areas import area_a_json
from backend.catalogos_por_archivo import CatalogoEditar, areas_de, areas_del_catalogo
from backend.centros import centro_a_json
from backend.centros_por_archivo import centros_del_catalogo
from backend.db.modelos import Area, Centro
from backend.errores import ErrorDeLaApi
from backend.inactivacion import lineas_del_generico, reglas_por_aplicar
from presupuesto.cambio_de_centro import (
    CambioDeCentro,
    validar_cambio_de_centro,
    validar_cambio_de_tipo,
)
from presupuesto.catalogos import (
    FilaDeArea,
    FilaDeCentro,
    buscar_errores_de_areas,
    buscar_errores_de_centros,
)
from presupuesto.clasificacion import TipoCeco
from presupuesto.real import ErrorDeFila

Codigo = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=30)]
Nombre = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200)]
Tipo = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=15)]

rutas_de_los_catalogos_a_mano = APIRouter(prefix="/empresas/{empresa_id}")
rutas = rutas_de_los_catalogos_a_mano


class AreaNueva(BaseModel):
    codigo: Codigo
    nombre: Nombre
    area_superior_id: uuid.UUID | None = None


class CentroNuevo(BaseModel):
    codigo: Codigo
    nombre: Nombre
    codigo_superior: Codigo | None = None
    tipo: Tipo
    area_id: uuid.UUID


class NombreNuevo(BaseModel):
    nombre: Nombre


class CambiosDeCentro(BaseModel):
    """Lo que no viene no cambia; `codigo_superior` en null lo deja en la raíz."""

    nombre: Nombre | None = None
    codigo_superior: Codigo | None = None
    tipo: TipoCeco | None = None
    area_id: uuid.UUID | None = None


@rutas.post("/areas", status_code=201)
def agregar_area(empresa_id: uuid.UUID, datos: AreaNueva, sesion: CatalogoEditar) -> dict[str, Any]:
    """Pasa por las mismas reglas que una fila de la plantilla."""
    areas = areas_de(sesion, empresa_id)
    codigos = {area.id: area.codigo for area in areas}
    superior = datos.area_superior_id
    del_superior = None
    if superior is not None:
        del_superior = _codigo_del_area(codigos, superior, "El área superior")
    fila = FilaDeArea(1, datos.codigo, datos.nombre, del_superior)
    existentes = areas_del_catalogo(sesion, empresa_id)
    _exigir_sin_errores(buscar_errores_de_areas([fila], existentes))
    area = Area(
        id=uuid.uuid4(), empresa_id=empresa_id, codigo=datos.codigo, nombre=datos.nombre,
        area_superior_id=superior, activa=True,
    )
    sesion.add(area)
    sesion.flush()
    return area_a_json(area)


@rutas.patch("/areas/{area_id}")
def renombrar_area(
    empresa_id: uuid.UUID, area_id: uuid.UUID, datos: NombreNuevo, sesion: CatalogoEditar
) -> dict[str, Any]:
    """El código no cambia (decisión 49), y el nombre nuevo no puede ser de otra área."""
    area = sesion.get(Area, area_id)
    if area is None or area.empresa_id != empresa_id:
        raise ErrorDeLaApi(404, f"No existe el área {area_id}")
    otra = sesion.scalar(
        select(Area.id).where(
            Area.empresa_id == empresa_id, Area.nombre == datos.nombre, Area.id != area_id
        )
    )
    if otra is not None:
        raise ErrorDeLaApi(422, f"El nombre «{datos.nombre}» ya es de otra área")
    area.nombre = datos.nombre
    sesion.flush()
    return area_a_json(area)


@rutas.post("/centros", status_code=201)
def agregar_centro(
    empresa_id: uuid.UUID, datos: CentroNuevo, sesion: CatalogoEditar
) -> dict[str, Any]:
    """Pasa por las mismas reglas que una fila de la plantilla."""
    codigos = {area.id: area.codigo for area in areas_de(sesion, empresa_id)}
    del_area = _codigo_del_area(codigos, datos.area_id)
    fila = FilaDeCentro(1, datos.codigo, datos.nombre, datos.codigo_superior, datos.tipo, del_area)
    existentes = centros_del_catalogo(sesion, empresa_id)
    areas = areas_del_catalogo(sesion, empresa_id)
    _exigir_sin_errores(buscar_errores_de_centros([fila], existentes, areas))
    centro = Centro(
        empresa_id=empresa_id, codigo=datos.codigo, nombre=datos.nombre,
        codigo_superior=datos.codigo_superior, tipo=datos.tipo, area_id=datos.area_id, activo=True,
    )
    sesion.add(centro)
    sesion.flush()
    return centro_a_json(centro)


@rutas.patch("/centros/{codigo}")
def cambiar_centro(
    empresa_id: uuid.UUID, codigo: str, datos: CambiosDeCentro, sesion: CatalogoEditar
) -> dict[str, Any]:
    """El código no cambia: con él lo amarran lo real, las reglas y las líneas (70 y 125)."""
    centro = sesion.get(Centro, (empresa_id, codigo))
    if centro is None:
        raise ErrorDeLaApi(404, f"No existe el centro {codigo}")
    cambia_el_superior = "codigo_superior" in datos.model_fields_set
    superior = datos.codigo_superior if cambia_el_superior else centro.codigo_superior
    area_id = datos.area_id or centro.area_id
    tipo = datos.tipo or TipoCeco(centro.tipo)
    codigos = {area.id: area.codigo for area in areas_de(sesion, empresa_id)}
    cambio = CambioDeCentro(superior, _codigo_del_area(codigos, area_id))
    _validar_el_cambio(sesion, empresa_id, codigo, cambio, tipo)
    centro.nombre = datos.nombre or centro.nombre
    centro.codigo_superior, centro.area_id, centro.tipo = superior, area_id, tipo.value
    sesion.flush()
    return centro_a_json(centro)


def _validar_el_cambio(
    sesion: Session, empresa_id: uuid.UUID, codigo: str, cambio: CambioDeCentro, tipo: TipoCeco
) -> None:
    """El área y el superior, contra el catálogo (125); el tipo, contra sus reglas y líneas."""
    areas = areas_del_catalogo(sesion, empresa_id)
    centros = centros_del_catalogo(sesion, empresa_id)
    reglas = reglas_por_aplicar(sesion, empresa_id)
    lineas = lineas_del_generico(sesion, empresa_id, codigo)
    try:
        validar_cambio_de_centro(codigo, cambio, centros, areas)
        validar_cambio_de_tipo(codigo, tipo, reglas, lineas)
    except ValueError as error:
        raise ErrorDeLaApi(422, str(error)) from error


def _codigo_del_area(
    codigos: Mapping[uuid.UUID, str], area_id: uuid.UUID, sujeto: str = "El área"
) -> str:
    """La regla nombra las áreas por su código (decisión 49), y la API, por su id."""
    if area_id not in codigos:
        raise ErrorDeLaApi(422, f"{sujeto} {area_id} no es de esta empresa")
    return codigos[area_id]


def _exigir_sin_errores(errores: Sequence[ErrorDeFila]) -> None:
    if errores:
        raise ErrorDeLaApi(422, errores[0].mensaje)
