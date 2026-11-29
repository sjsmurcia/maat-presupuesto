"""Un error de la API: la pantalla muestra su mensaje tal cual (handoff)."""

from fastapi import Request
from fastapi.responses import JSONResponse

DATOS_INVALIDOS = (
    "Faltan datos o no tienen la forma correcta. Revisa lo que escribiste y vuelve a intentarlo."
)


class ErrorDeLaApi(Exception):
    def __init__(self, codigo: int, mensaje: str, encabezados: dict[str, str] | None = None):
        super().__init__(mensaje)
        self.codigo = codigo
        self.mensaje = mensaje
        self.encabezados = encabezados


def responder_error(_peticion: Request, error: Exception) -> JSONResponse:
    assert isinstance(error, ErrorDeLaApi)
    return JSONResponse(
        status_code=error.codigo, content={"mensaje": error.mensaje}, headers=error.encabezados
    )


def responder_datos_invalidos(_peticion: Request, _error: Exception) -> JSONResponse:
    """El 422 con el mismo contrato que los demás errores, sin el detalle en inglés de FastAPI."""
    return JSONResponse(status_code=422, content={"mensaje": DATOS_INVALIDOS})
