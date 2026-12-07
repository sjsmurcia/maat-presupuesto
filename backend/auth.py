"""Login, refresh, logout y cambio de contraseña como en Maat (decisión 51), con el refresh
en una cookie (54)."""

import uuid
from datetime import UTC, datetime, timedelta
from functools import cache
from typing import Annotated
from urllib.parse import urlsplit

from fastapi import APIRouter, Cookie, Depends, Request, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pwdlib import PasswordHash
from pydantic import BaseModel, Field
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from backend.configuracion import Configuracion, configuracion_de_la_api, hasher_de_la_api
from backend.db.modelos import Sesion, Usuario
from backend.db.sesion import sesion_de_la_api
from backend.errores import ErrorDeLaApi
from backend.seguridad import (
    LARGO_MINIMO_DE_LA_PASSWORD,
    TokenInvalidoError,
    es_el_mismo_hash,
    emitir_jwt,
    generar_refresh,
    hash_refresh,
    hashear_password,
    partir_refresh,
    verificar_jwt,
    verificar_password,
)

# Un solo mensaje para correo inexistente, contraseña mala o usuario inactivo:
# así nadie averigua qué cuentas existen.
CREDENCIALES_INVALIDAS = (
    "El correo o la contraseña no coinciden. Revisa los dos y vuelve a intentarlo."
)
SESION_VENCIDA = "La sesión venció. Vuelve a entrar."
ORIGEN_AJENO = "El pedido no viene del sitio de Maat Presupuesto."
PASSWORD_ACTUAL_INCORRECTA = (
    "La contraseña actual no es la correcta. Revísala y vuelve a intentarlo."
)
PASSWORD_CORTA = f"La contraseña nueva necesita {LARGO_MINIMO_DE_LA_PASSWORD} caracteres o más."
PASSWORD_IGUAL = "La contraseña nueva tiene que ser distinta de la actual."
BEARER = {"WWW-Authenticate": "Bearer"}
COOKIE_REFRESH = "mp_refresh"
# El JavaScript no la lee y otro sitio no la manda; la ruta es donde se monta rutas_de_auth.
ATRIBUTOS_DE_LA_COOKIE = {
    "path": "/api/auth", "secure": True, "httponly": True, "samesite": "strict"
}

SesionApi = Annotated[Session, Depends(sesion_de_la_api)]
Config = Annotated[Configuracion, Depends(configuracion_de_la_api)]
Hasher = Annotated[PasswordHash, Depends(hasher_de_la_api)]
Credenciales = Annotated[
    HTTPAuthorizationCredentials | None, Depends(HTTPBearer(auto_error=False))
]
CookieDelRefresh = Annotated[str | None, Cookie(alias=COOKIE_REFRESH, max_length=512)]

rutas_de_auth = APIRouter(prefix="/auth")


class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=320)
    password: str = Field(min_length=1, max_length=1024)


class CambioDePassword(BaseModel):
    actual: str = Field(min_length=1, max_length=1024)
    # El largo mínimo lo revisa la ruta, para responder con su mensaje y no con el genérico.
    nueva: str = Field(max_length=1024)


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int  # segundos de vida del access token


class RefrescoResponse(TokenResponse):
    # Al recargar, la app no sabe quién entró: el correo rehace la sesión (decisión 129).
    correo: str


def usuario_actual(config: Config, credenciales: Credenciales) -> uuid.UUID:
    """Quién hace la petición, según su JWT de acceso: firma, vencimiento y tipo."""
    if credenciales is None:
        raise ErrorDeLaApi(401, "Inicia sesión para continuar.", BEARER)
    try:
        payload = verificar_jwt(config.jwt_secreto, credenciales.credentials, tipo_esperado="access")
        return uuid.UUID(payload["sub"])
    except (TokenInvalidoError, ValueError) as error:
        raise ErrorDeLaApi(401, SESION_VENCIDA, BEARER) from error


UsuarioActual = Annotated[uuid.UUID, Depends(usuario_actual)]


def revisar_origen(peticion: Request) -> None:
    """Rechaza lo que un navegador manda desde otro sitio (CSRF). Sin Origin no es un navegador."""
    origen = peticion.headers.get("origin")
    if origen is not None and urlsplit(origen).netloc != peticion.headers.get("host"):
        raise ErrorDeLaApi(403, ORIGEN_AJENO)


DelSitio = Depends(revisar_origen)


@rutas_de_auth.post("/login")
def iniciar_sesion(
    datos: LoginRequest, respuesta: Response, sesion: SesionApi, config: Config, hasher: Hasher
) -> TokenResponse:
    usuario = sesion.scalar(select(Usuario).where(Usuario.email == datos.email.strip().lower()))
    if not _credenciales_validas(hasher, usuario, datos.password):
        raise ErrorDeLaApi(401, CREDENCIALES_INVALIDAS)
    tokens = _emitir_tokens(sesion, config, usuario.id, respuesta)
    sesion.commit()
    return tokens


@rutas_de_auth.post("/refresh", dependencies=[DelSitio])
def refrescar(
    respuesta: Response, sesion: SesionApi, config: Config, refresh: CookieDelRefresh = None
) -> RefrescoResponse:
    """Rota el refresh: el viejo deja de valer, y si alguien lo vuelve a usar se presume
    robado y se cierran todas las sesiones de ese usuario."""
    fila = _sesion_del_refresh(sesion, refresh, bloquear=True)
    if fila is None:
        raise _sesion_vencida()
    if fila.revocado_en is not None:
        _revocar_todas(sesion, fila.usuario_id)
        sesion.commit()
        raise _sesion_vencida()
    usuario = sesion.get_one(Usuario, fila.usuario_id)
    if not _esta_viva(fila, usuario):
        raise _sesion_vencida()
    fila.revocado_en = datetime.now(UTC)
    tokens = _emitir_tokens(sesion, config, fila.usuario_id, respuesta)
    sesion.commit()
    return RefrescoResponse(**tokens.model_dump(), correo=usuario.email)


@rutas_de_auth.post("/logout", status_code=204, dependencies=[DelSitio])
def cerrar_sesion(
    respuesta: Response, sesion: SesionApi, usuario: UsuarioActual, refresh: CookieDelRefresh = None
) -> None:
    """Si el refresh no es de este usuario o ya no vale, no pasa nada: no se revela."""
    respuesta.delete_cookie(COOKIE_REFRESH, **ATRIBUTOS_DE_LA_COOKIE)
    fila = _sesion_del_refresh(sesion, refresh, bloquear=False)
    if fila is not None and fila.usuario_id == usuario and fila.revocado_en is None:
        fila.revocado_en = datetime.now(UTC)
        sesion.commit()


@rutas_de_auth.post("/password", status_code=204, dependencies=[DelSitio])
def cambiar_password(
    datos: CambioDePassword, sesion: SesionApi, hasher: Hasher, refresh: CookieDelRefresh = None
) -> None:
    """Con la cookie y no con el Bearer: las rutas /auth/ no renuevan un acceso vencido (54).
    Cierra las demás sesiones del usuario; la de este navegador sigue abierta."""
    fila, usuario = _sesion_abierta(sesion, refresh)
    _revisar_la_nueva(datos)  # antes que la actual: un pedido mal hecho no gasta un Argon2
    if not verificar_password(hasher, datos.actual, usuario.hash_password)[0]:
        raise ErrorDeLaApi(422, PASSWORD_ACTUAL_INCORRECTA)
    usuario.hash_password = hashear_password(hasher, datos.nueva)
    _revocar_todas(sesion, usuario.id, salvo=fila.id)
    sesion.commit()


def _sesion_abierta(sesion: Session, refresh: str | None) -> tuple[Sesion, Usuario]:
    """La sesión de la cookie y su usuario; si ya no vale, el 401 de la sesión vencida."""
    fila = _sesion_del_refresh(sesion, refresh, bloquear=True)
    if fila is None or fila.revocado_en is not None:
        raise _sesion_vencida()
    usuario = sesion.get_one(Usuario, fila.usuario_id)
    if not _esta_viva(fila, usuario):
        raise _sesion_vencida()
    return fila, usuario


def _revisar_la_nueva(datos: CambioDePassword) -> None:
    if len(datos.nueva) < LARGO_MINIMO_DE_LA_PASSWORD:
        raise ErrorDeLaApi(422, PASSWORD_CORTA)
    if datos.nueva == datos.actual:
        raise ErrorDeLaApi(422, PASSWORD_IGUAL)


@cache
def _hash_de_sacrificio(hasher: PasswordHash) -> str:
    """Se verifica cuando el correo no existe, para que el tiempo no delate qué cuentas hay."""
    return hashear_password(hasher, "de-sacrificio-para-un-tiempo-parejo")


def _credenciales_validas(hasher: PasswordHash, usuario: Usuario | None, password: str) -> bool:
    if usuario is None:
        verificar_password(hasher, password, _hash_de_sacrificio(hasher))
        return False
    valida, _ = verificar_password(hasher, password, usuario.hash_password)
    return valida and usuario.activo


def _emitir_tokens(
    sesion: Session, config: Configuracion, usuario_id: uuid.UUID, respuesta: Response
) -> TokenResponse:
    """El refresh nuevo va en la cookie; el cuerpo lleva solo el acceso."""
    sesion_id = uuid.uuid4()
    refresh, refresh_hash = generar_refresh(sesion_id)
    duracion = timedelta(days=config.refresh_ttl_dias)
    vence = datetime.now(UTC) + duracion
    sesion.add(
        Sesion(id=sesion_id, usuario_id=usuario_id, refresh_token_hash=refresh_hash, expira_en=vence)
    )
    segundos = int(duracion.total_seconds())
    respuesta.set_cookie(COOKIE_REFRESH, refresh, max_age=segundos, **ATRIBUTOS_DE_LA_COOKIE)
    ttl = timedelta(minutes=config.jwt_ttl_acceso_min)
    acceso = emitir_jwt(config.jwt_secreto, usuario_id=usuario_id, tipo="access", ttl=ttl)
    return TokenResponse(access_token=acceso, expires_in=int(ttl.total_seconds()))


def _esta_viva(fila: Sesion, usuario: Usuario) -> bool:
    return fila.expira_en > datetime.now(UTC) and usuario.activo


def _sesion_vencida() -> ErrorDeLaApi:
    """El 401 del refresh: también le pide al navegador borrar la cookie, que ya no sirve."""
    borrar = Response()
    borrar.delete_cookie(COOKIE_REFRESH, **ATRIBUTOS_DE_LA_COOKIE)
    return ErrorDeLaApi(401, SESION_VENCIDA, {"set-cookie": borrar.headers["set-cookie"]})


def _sesion_del_refresh(sesion: Session, token: str | None, *, bloquear: bool) -> Sesion | None:
    """La fila del refresh si el token está bien formado y su secreto coincide."""
    if token is None:
        return None
    partes = partir_refresh(token)
    if partes is None:
        return None
    fila = sesion.get(Sesion, partes[0], with_for_update=bloquear)
    if fila is None or not es_el_mismo_hash(fila.refresh_token_hash, hash_refresh(partes[1])):
        return None
    return fila


def _revocar_todas(
    sesion: Session, usuario_id: uuid.UUID, *, salvo: uuid.UUID | None = None
) -> None:
    abiertas = update(Sesion).where(Sesion.usuario_id == usuario_id, Sesion.revocado_en.is_(None))
    if salvo is not None:
        abiertas = abiertas.where(Sesion.id != salvo)
    sesion.execute(abiertas.values(revocado_en=func.now()))
