"""La API de Maat Presupuesto: traduce HTTP; las reglas las decide el dominio."""

from fastapi import APIRouter, FastAPI
from fastapi.exceptions import RequestValidationError

from backend.ajustes import rutas_de_los_ajustes
from backend.aprobacion_de_los_ajustes import rutas_de_la_aprobacion
from backend.areas import rutas_de_areas
from backend.auth import rutas_de_auth
from backend.bases import rutas_de_las_bases
from backend.bases_por_archivo import rutas_de_las_bases_por_archivo
from backend.cargas_del_real import rutas_del_real
from backend.catalogos_a_mano import rutas_de_los_catalogos_a_mano
from backend.catalogos_por_archivo import rutas_de_los_catalogos_por_archivo
from backend.centros import rutas_de_centros
from backend.centros_por_archivo import rutas_de_los_centros_por_archivo
from backend.cierre import rutas_del_cierre
from backend.cuentas import rutas_de_cuentas
from backend.cuentas_a_mano import rutas_de_las_cuentas_a_mano
from backend.cuentas_por_archivo import rutas_de_las_cuentas_por_archivo
from backend.ejercicios import rutas_de_ejercicios
from backend.empresas import rutas_de_empresas
from backend.errores import ErrorDeLaApi, responder_datos_invalidos, responder_error
from backend.inactivacion import rutas_de_la_inactivacion
from backend.lineas import rutas_de_lineas
from backend.lineas_por_archivo import rutas_de_las_lineas_por_archivo
from backend.periodos import rutas_de_periodos
from backend.reglas import rutas_de_las_reglas
from backend.reportes import rutas_de_los_reportes
from backend.roles import rutas_de_permisos, rutas_de_roles
from backend.tablero import rutas_del_tablero
from backend.usuarios import rutas_de_usuarios
from backend.vista_del_presupuesto import rutas_de_la_vista

app = FastAPI(title="Maat Presupuesto")
app.add_exception_handler(ErrorDeLaApi, responder_error)
app.add_exception_handler(RequestValidationError, responder_datos_invalidos)
api = APIRouter(prefix="/api")


@api.get("/salud")
def ver_salud() -> dict[str, str]:
    """No toca la base: el healthcheck responde aunque la base esté dormida."""
    return {"estado": "ok"}


api.include_router(rutas_de_auth)
api.include_router(rutas_de_empresas)
api.include_router(rutas_de_cuentas)
api.include_router(rutas_de_areas)
api.include_router(rutas_de_centros)
api.include_router(rutas_de_los_catalogos_por_archivo)
api.include_router(rutas_de_los_centros_por_archivo)
api.include_router(rutas_de_las_cuentas_por_archivo)
api.include_router(rutas_de_las_cuentas_a_mano)
api.include_router(rutas_de_los_catalogos_a_mano)
api.include_router(rutas_de_la_inactivacion)
api.include_router(rutas_de_ejercicios)
api.include_router(rutas_de_lineas)
api.include_router(rutas_de_las_lineas_por_archivo)
api.include_router(rutas_de_periodos)
api.include_router(rutas_de_la_vista)
api.include_router(rutas_de_los_ajustes)
api.include_router(rutas_de_la_aprobacion)
api.include_router(rutas_del_real)
api.include_router(rutas_de_las_bases)
api.include_router(rutas_de_las_bases_por_archivo)
api.include_router(rutas_de_las_reglas)
api.include_router(rutas_del_cierre)
api.include_router(rutas_del_tablero)
api.include_router(rutas_de_los_reportes)
api.include_router(rutas_de_usuarios)
api.include_router(rutas_de_roles)
api.include_router(rutas_de_permisos)
app.include_router(api)
