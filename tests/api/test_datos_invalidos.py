"""Un dato que falta o viene mal responde 422 con el mismo contrato que los demás errores."""

import pytest
from fastapi.testclient import TestClient

from backend.errores import DATOS_INVALIDOS


@pytest.mark.parametrize(
    "cuerpo",
    [{"email": "", "password": ""}, {"email": "analista@ejemplo.edu"}, {}],
)
def test_login_con_datos_vacios_o_que_faltan_devuelve_422_con_el_mensaje(
    cliente_sin_base: TestClient, cuerpo: dict[str, str]
) -> None:
    # Act
    respuesta = cliente_sin_base.post("/api/auth/login", json=cuerpo)
    # Assert: el mensaje en español que muestra la pantalla, sin el detalle en inglés de FastAPI
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": DATOS_INVALIDOS}
