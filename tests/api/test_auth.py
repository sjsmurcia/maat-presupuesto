from http.cookies import Morsel, SimpleCookie

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from backend.auth import (
    COOKIE_REFRESH,
    CREDENCIALES_INVALIDAS,
    ORIGEN_AJENO,
    PASSWORD_ACTUAL_INCORRECTA,
    PASSWORD_CORTA,
    PASSWORD_IGUAL,
    SESION_VENCIDA,
)
from backend.errores import DATOS_INVALIDOS
from backend.seguridad import verificar_jwt
from tests.api.datos_de_prueba import (
    ANALISTA,
    CONFIGURACION,
    INACTIVO,
    PASSWORD,
    encabezado_de,
    ejecutar_sql,
)

OTRO_SITIO = "https://otro-sitio.example"
TREINTA_DIAS = str(30 * 24 * 60 * 60)
NUEVA = "otra-contraseña-de-prueba"  # noqa: S105


def _entrar(
    cliente: TestClient, email: str = "analista@ejemplo.edu", password: str = PASSWORD
) -> Response:
    return cliente.post("/api/auth/login", json={"email": email, "password": password})


def _refresco_de(respuesta: Response) -> str:
    return respuesta.cookies[COOKIE_REFRESH]


def _con_la_cookie(refresh: str | None, **encabezados: str) -> dict[str, str]:
    """Lo que manda el navegador: esta cookie (o ninguna), no la que guardó el cliente."""
    if refresh is not None:
        encabezados["Cookie"] = f"{COOKIE_REFRESH}={refresh}"
    return encabezados


def _refrescar(cliente: TestClient, refresh: str | None, **encabezados: str) -> Response:
    cliente.cookies.clear()
    return cliente.post("/api/auth/refresh", headers=_con_la_cookie(refresh, **encabezados))


def _salir(cliente: TestClient, refresh: str, **encabezados: str) -> Response:
    cliente.cookies.clear()
    return cliente.post("/api/auth/logout", headers=_con_la_cookie(refresh, **encabezados))


def _cambiar(
    cliente: TestClient,
    refresh: str | None,
    *,
    actual: str = PASSWORD,
    nueva: str = NUEVA,
    **encabezados: str,
) -> Response:
    """Sin el Bearer: la ruta se autentica con la cookie del refresco, como /refresh."""
    cliente.cookies.clear()
    return cliente.post(
        "/api/auth/password",
        json={"actual": actual, "nueva": nueva},
        headers=_con_la_cookie(refresh, **encabezados),
    )


def _cookie_puesta(respuesta: Response) -> Morsel[str]:
    return SimpleCookie(respuesta.headers["set-cookie"])[COOKIE_REFRESH]


def test_login_con_credenciales_buenas_devuelve_el_acceso_del_usuario_sin_el_refresco(
    cliente: TestClient,
) -> None:
    # Act
    respuesta = _entrar(cliente, email="  Analista@Ejemplo.edu ")
    # Assert: el refresco no viaja en el cuerpo, donde el JavaScript lo podría leer
    cuerpo = respuesta.json()
    assert respuesta.status_code == 200
    assert sorted(cuerpo) == ["access_token", "expires_in", "token_type"]
    assert (cuerpo["token_type"], cuerpo["expires_in"]) == ("bearer", 900)
    acceso = verificar_jwt(CONFIGURACION.jwt_secreto, cuerpo["access_token"], tipo_esperado="access")
    assert acceso["sub"] == str(ANALISTA)


def test_login_pone_el_refresco_en_una_cookie_que_el_javascript_no_lee(cliente: TestClient) -> None:
    # Act
    cookie = _cookie_puesta(_entrar(cliente))
    # Assert
    assert (cookie["httponly"], cookie["secure"], cookie["samesite"]) == (True, True, "strict")
    assert (cookie["path"], cookie["max-age"]) == ("/api/auth", TREINTA_DIAS)


@pytest.mark.parametrize(
    ("email", "password"),
    [
        ("analista@ejemplo.edu", "otra-contraseña"),
        ("nadie@ejemplo.edu", PASSWORD),
        ("inactivo@ejemplo.edu", PASSWORD),
    ],
)
def test_login_con_credenciales_malas_o_inactivo_devuelve_401_con_el_mismo_mensaje(
    cliente: TestClient, email: str, password: str
) -> None:
    # Act
    respuesta = _entrar(cliente, email, password)
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": CREDENCIALES_INVALIDAS}
    assert "set-cookie" not in respuesta.headers


def test_refresh_devuelve_un_acceso_nuevo_rota_la_cookie_y_la_vieja_ya_no_vale(
    cliente: TestClient,
) -> None:
    # Arrange
    viejo = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _refrescar(cliente, viejo)
    # Assert
    nuevo = _refresco_de(respuesta)
    assert respuesta.status_code == 200
    assert sorted(respuesta.json()) == ["access_token", "correo", "expires_in", "token_type"]
    assert nuevo != viejo
    assert _refrescar(cliente, nuevo).status_code == 200


def test_refresh_devuelve_el_correo_del_usuario_para_rehacer_la_sesion(
    cliente: TestClient,
) -> None:
    # Arrange: al recargar, la app no sabe quién entró (decisión 129)
    refresh = _refresco_de(_entrar(cliente, email="  Analista@Ejemplo.edu "))
    # Act
    respuesta = _refrescar(cliente, refresh)
    # Assert: el correo como lo guarda la base
    assert respuesta.json()["correo"] == "analista@ejemplo.edu"


def test_refresh_reusado_cierra_todas_las_sesiones_del_usuario(cliente: TestClient) -> None:
    # Arrange: el viejo se rota y alguien lo vuelve a usar
    viejo = _refresco_de(_entrar(cliente))
    nuevo = _refresco_de(_refrescar(cliente, viejo))
    # Act
    reuso = _refrescar(cliente, viejo)
    # Assert: el reuso falla y también el nuevo, que quedó revocado
    assert reuso.status_code == 401
    assert reuso.json() == {"mensaje": SESION_VENCIDA}
    assert _refrescar(cliente, nuevo).status_code == 401


@pytest.mark.parametrize("refresh", [None, "mal-formado", "00000000-0000-0000-0000-000000000000.x"])
def test_refresh_sin_cookie_inexistente_o_mal_formada_devuelve_401(
    cliente: TestClient, refresh: str | None
) -> None:
    # Act
    respuesta = _refrescar(cliente, refresh)
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": SESION_VENCIDA}


def test_refresh_rechazado_le_pide_al_navegador_borrar_la_cookie(cliente: TestClient) -> None:
    # Act
    cookie = _cookie_puesta(_refrescar(cliente, "mal-formado"))
    # Assert: misma ruta que la cookie puesta, o el navegador no la borra
    assert (cookie.value, cookie["max-age"], cookie["path"]) == ("", "0", "/api/auth")


def test_refresh_desde_otro_sitio_devuelve_403_y_no_rota(cliente: TestClient) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _refrescar(cliente, refresh, Origin=OTRO_SITIO)
    # Assert: el refresco sigue valiendo, porque ni se miró
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": ORIGEN_AJENO}
    assert _refrescar(cliente, refresh).status_code == 200


def test_refresh_desde_el_mismo_sitio_funciona(cliente: TestClient) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _refrescar(cliente, refresh, Origin="https://testserver")
    # Assert
    assert respuesta.status_code == 200


def test_logout_revoca_el_refresh_y_borra_la_cookie(cliente: TestClient) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _salir(cliente, refresh, **encabezado_de(ANALISTA))
    # Assert
    borrada = _cookie_puesta(respuesta)
    assert (respuesta.status_code, borrada["max-age"], borrada["path"]) == (204, "0", "/api/auth")
    assert _refrescar(cliente, refresh).status_code == 401


def test_logout_desde_otro_sitio_devuelve_403_y_no_revoca(cliente: TestClient) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _salir(cliente, refresh, Origin=OTRO_SITIO, **encabezado_de(ANALISTA))
    # Assert
    assert respuesta.status_code == 403
    assert _refrescar(cliente, refresh).status_code == 200


def test_logout_sin_token_de_acceso_devuelve_401(cliente: TestClient) -> None:
    # Act
    respuesta = _salir(cliente, "x.y")
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": "Inicia sesión para continuar."}
    assert respuesta.headers["WWW-Authenticate"] == "Bearer"


def test_refresh_vencido_devuelve_401(cliente: TestClient, motor: Engine) -> None:
    # Arrange: la sesión venció ayer
    refresh = _refresco_de(_entrar(cliente))
    ejecutar_sql(
        motor, "UPDATE sesiones SET expira_en = now() - interval '1 day' WHERE usuario_id = :u",
        u=ANALISTA,
    )
    # Act
    respuesta = _refrescar(cliente, refresh)
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": SESION_VENCIDA}


def test_refresh_de_un_usuario_desactivado_devuelve_401(cliente: TestClient, motor: Engine) -> None:
    # Arrange: entró, y después lo desactivaron
    refresh = _refresco_de(_entrar(cliente))
    ejecutar_sql(motor, "UPDATE usuarios SET activo = false WHERE id = :u", u=ANALISTA)
    # Act
    respuesta = _refrescar(cliente, refresh)
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": SESION_VENCIDA}


def test_refresh_con_la_sesion_buena_y_el_secreto_cambiado_devuelve_401(cliente: TestClient) -> None:
    # Arrange: la sesión existe, pero el secreto no es el suyo
    sesion_id, _, _ = _refresco_de(_entrar(cliente)).partition(".")
    # Act
    respuesta = _refrescar(cliente, f"{sesion_id}.un-secreto-adivinado")
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": SESION_VENCIDA}


def test_logout_con_el_refresh_de_otro_usuario_no_lo_revoca(cliente: TestClient) -> None:
    # Arrange: el refresh es del analista y el logout lo pide otro usuario
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _salir(cliente, refresh, **encabezado_de(INACTIVO))
    # Assert: responde igual, sin revelar nada, y el refresh del analista sigue valiendo
    assert respuesta.status_code == 204
    assert _refrescar(cliente, refresh).status_code == 200


def test_cambiar_password_con_la_actual_buena_devuelve_204_y_entra_solo_la_nueva(
    cliente: TestClient,
) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _cambiar(cliente, refresh)
    # Assert
    assert respuesta.status_code == 204
    assert _entrar(cliente, password=NUEVA).status_code == 200
    assert _entrar(cliente, password=PASSWORD).status_code == 401


def test_cambiar_password_cierra_las_otras_sesiones_y_deja_la_de_este_navegador(
    cliente: TestClient,
) -> None:
    # Arrange: el mismo usuario entró desde dos navegadores
    este = _refresco_de(_entrar(cliente))
    otro = _refresco_de(_entrar(cliente))
    # Act
    _cambiar(cliente, este)
    # Assert
    assert _refrescar(cliente, este).status_code == 200
    assert _refrescar(cliente, otro).status_code == 401


def test_cambiar_password_con_la_actual_mala_devuelve_422_y_no_cambia_nada(
    cliente: TestClient,
) -> None:
    # Arrange
    este = _refresco_de(_entrar(cliente))
    otro = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _cambiar(cliente, este, actual="no-es-la-actual-de-nadie")
    # Assert: la contraseña sigue siendo la misma y la otra sesión sigue abierta
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": PASSWORD_ACTUAL_INCORRECTA}
    assert _entrar(cliente, password=PASSWORD).status_code == 200
    assert _refrescar(cliente, otro).status_code == 200


@pytest.mark.parametrize(
    ("nueva", "mensaje"),
    [("contraseña-de15", PASSWORD_CORTA), (PASSWORD, PASSWORD_IGUAL)],
    ids=["corta", "igual-a-la-actual"],
)
def test_cambiar_password_con_una_nueva_corta_o_igual_devuelve_422(
    cliente: TestClient, nueva: str, mensaje: str
) -> None:
    # Arrange: la corta tiene 15 caracteres y 16 bytes, porque cuenta caracteres
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _cambiar(cliente, refresh, nueva=nueva)
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": mensaje}


@pytest.mark.parametrize("nueva", ["dieciseis-letras", "contraseña-de-16"])
def test_cambiar_password_con_16_caracteres_justos_la_acepta(
    cliente: TestClient, nueva: str
) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _cambiar(cliente, refresh, nueva=nueva)
    # Assert
    assert respuesta.status_code == 204


@pytest.mark.parametrize("refresh", [None, "mal-formado"])
def test_cambiar_password_sin_cookie_o_mal_formada_devuelve_401(
    cliente: TestClient, refresh: str | None
) -> None:
    # Act
    respuesta = _cambiar(cliente, refresh)
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": SESION_VENCIDA}


@pytest.mark.parametrize(
    "sql",
    [
        "UPDATE sesiones SET revocado_en = now() WHERE usuario_id = :u",
        "UPDATE sesiones SET expira_en = now() - interval '1 day' WHERE usuario_id = :u",
        "UPDATE usuarios SET activo = false WHERE id = :u",
    ],
    ids=["revocada", "vencida", "usuario-inactivo"],
)
def test_cambiar_password_con_la_sesion_que_ya_no_vale_devuelve_401(
    cliente: TestClient, motor: Engine, sql: str
) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    ejecutar_sql(motor, sql, u=ANALISTA)
    # Act
    respuesta = _cambiar(cliente, refresh)
    # Assert
    assert respuesta.status_code == 401
    assert respuesta.json() == {"mensaje": SESION_VENCIDA}


def test_cambiar_password_desde_otro_sitio_devuelve_403_y_no_la_cambia(
    cliente: TestClient,
) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    # Act
    respuesta = _cambiar(cliente, refresh, Origin=OTRO_SITIO)
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": ORIGEN_AJENO}
    assert _entrar(cliente, password=PASSWORD).status_code == 200


@pytest.mark.parametrize(
    "cuerpo",
    [{}, {"actual": "", "nueva": NUEVA}, {"actual": PASSWORD, "nueva": "x" * 1025}],
    ids=["vacio", "sin-la-actual", "nueva-de-1025"],
)
def test_cambiar_password_sin_los_datos_o_demasiado_largos_devuelve_422(
    cliente: TestClient, cuerpo: dict[str, str]
) -> None:
    # Arrange
    refresh = _refresco_de(_entrar(cliente))
    cliente.cookies.clear()
    # Act
    respuesta = cliente.post("/api/auth/password", json=cuerpo, headers=_con_la_cookie(refresh))
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": DATOS_INVALIDOS}
