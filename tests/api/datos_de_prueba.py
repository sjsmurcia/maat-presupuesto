"""Las empresas, los usuarios y el rol que usan los tests de la API."""

import uuid
from datetime import timedelta

from sqlalchemy import Engine, text

from backend.configuracion import Configuracion
from backend.seguridad import crear_hasher, emitir_jwt

EMPRESA_C = uuid.UUID("00000000-0000-0000-0000-00000000000c")
EMPRESA_D = uuid.UUID("00000000-0000-0000-0000-00000000000d")
ROL_DE_LA_API = "rol_api_prueba"

ANALISTA = uuid.UUID("00000000-0000-0000-0000-0000000000a1")  # analista en la empresa C
INACTIVO = uuid.UUID("00000000-0000-0000-0000-0000000000a2")
RESPONSABLE = uuid.UUID("00000000-0000-0000-0000-0000000000a3")  # responsable en D, de un área
# otro analista en la empresa C: aprueba lo que registra el primero (decisión 116)
SEGUNDO_ANALISTA = uuid.UUID("00000000-0000-0000-0000-0000000000a4")
AREA_D = uuid.UUID("00000000-0000-0000-0000-0000000000d1")
ADMINISTRACION = uuid.UUID("00000000-0000-0000-0000-0000000000c2")
NOMINA = uuid.UUID("00000000-0000-0000-0000-0000000000c3")  # sub-área de Administración
PASSWORD = "una-contraseña-de-prueba"  # noqa: S105
CORREO_NUEVO = "nueva@ejemplo.edu"  # el que dan de alta los tests; la limpieza lo borra
# Un rol propio de cada empresa (Jira MP-1, comentario 10379); la limpieza los borra.
ROL_DE_C = uuid.UUID("00000000-0000-0000-0000-0000000000c9")
ROL_DE_D = uuid.UUID("00000000-0000-0000-0000-0000000000d9")
CONFIGURACION = Configuracion(jwt_secreto="secreto-de-los-tests-de-la-api-0123456789")
# Argon2 barato: los parámetros de verdad pagan 64 MiB por hash.
HASHER = crear_hasher(tiempo=1, memoria_kib=8, paralelismo=1)


def encabezado_de(usuario_id: uuid.UUID) -> dict[str, str]:
    """El Bearer con el que entra un usuario, sin pasar por el login."""
    token = emitir_jwt(
        CONFIGURACION.jwt_secreto, usuario_id=usuario_id, tipo="access", ttl=timedelta(minutes=5)
    )
    return {"Authorization": f"Bearer {token}"}


def ejecutar_sql(motor: Engine, sql: str, **valores: object) -> None:
    """Cambia datos como dueño de la base, para armar un caso que la API no puede armar."""
    with motor.begin() as conexion:
        conexion.execute(text(sql), valores)


def crear_rol_propio(
    motor: Engine, rol_id: uuid.UUID, empresa_id: uuid.UUID, nombre: str, *permisos: str
) -> None:
    """Un rol de la empresa con esos permisos, como si la empresa lo hubiera creado."""
    ejecutar_sql(
        motor,
        "INSERT INTO roles (id, codigo, nombre, empresa_id) VALUES (:r, :c, :n, :e)",
        r=rol_id, c=nombre.lower().replace(" ", "_"), n=nombre, e=empresa_id,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO roles_permisos (rol_id, permiso_id)"
        " SELECT :r, id FROM permisos WHERE codigo = ANY(:p)",
        r=rol_id, p=list(permisos),
    )


def hacer_administrador(motor: Engine, usuario_id: uuid.UUID, empresa_id: uuid.UUID) -> None:
    """Le da el rol Administrador en esa empresa; si no tenía acceso, se lo crea (135)."""
    ejecutar_sql(
        motor,
        "INSERT INTO accesos (usuario_id, empresa_id, rol_id)"
        " SELECT :u, :e, id FROM roles WHERE codigo = 'administrador' AND empresa_id IS NULL"
        " ON CONFLICT (usuario_id, empresa_id) DO UPDATE SET rol_id = EXCLUDED.rol_id",
        u=usuario_id, e=empresa_id,
    )

def cerrar_hasta(motor: Engine, mes: int) -> None:
    """Cierra hasta ese mes el ejercicio 2027 de la empresa C, que ya está aprobado (95)."""
    ejecutar_sql(
        motor,
        "UPDATE ejercicios SET ultimo_mes_cerrado = :mes, estado = 'APROBADO', aprobado_en = now()"
        " WHERE empresa_id = :c AND anio = 2027",
        mes=mes, c=EMPRESA_C,
    )


def sembrar_un_responsable_en_c(motor: Engine) -> None:
    """El responsable de Administración en la empresa C; su centro CC-2600 es de una sub-área."""
    ejecutar_sql(
        motor,
        "INSERT INTO areas (id, empresa_id, codigo, nombre, area_superior_id) VALUES"
        " (:adm, :c, 'ADM', 'Administración', NULL), (:nom, :c, 'NOM', 'Nómina', :adm)",
        adm=ADMINISTRACION, nom=NOMINA, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO centros (empresa_id, codigo, nombre, tipo, area_id, activo)"
        " VALUES (:c, 'CC-2600', 'CC-2600', 'ESPECIFICO', :nom, true)",
        c=EMPRESA_C, nom=NOMINA,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO accesos (usuario_id, empresa_id, rol_id)"
        " SELECT :r, :c, id FROM roles WHERE codigo = 'responsable'",
        r=RESPONSABLE, c=EMPRESA_C,
    )
    ejecutar_sql(
        motor,
        "INSERT INTO accesos_areas (acceso_id, empresa_id, area_id)"
        " SELECT id, :c, :adm FROM accesos WHERE usuario_id = :r AND empresa_id = :c",
        r=RESPONSABLE, c=EMPRESA_C, adm=ADMINISTRACION,
    )
