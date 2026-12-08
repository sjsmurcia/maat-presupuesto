"""Las tablas de la base como modelos de SQLAlchemy, igual que en Maat.

El dominio (`presupuesto/`) no los conoce: un adaptador los traduce a sus datos.
Las migraciones crean estas mismas tablas, y un test revisa que no se separen.
"""

import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    Integer,
    Numeric,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    text,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

NATURALEZAS = ("ACTIVO", "PASIVO", "PATRIMONIO", "INGRESO", "COSTO", "GASTO")
TIPOS_DE_CENTRO = ("ESPECIFICO", "GENERICO", "INSTITUCIONAL", "CEBE")
ESTADOS_DEL_EJERCICIO = ("BORRADOR", "APROBADO")
DESTINOS = ("DIRECTO", "DISTRIBUIDO", "CENTRALIZADO")  # los de presupuesto.clasificacion
# Por qué un genérico se quedó con su monto (decisiones 12, 45 y 82).
MOTIVOS = ("SIN_REGLA", "NO_ALCANZA_PARA_LOS_FIJOS", "BASE_SIN_VALORES")
TIPOS_DE_AJUSTE = ("TRASLADO", "AUMENTO", "REBAJA")  # los de presupuesto.ajustes
ESTADOS_DEL_AJUSTE = ("PENDIENTE", "APROBADO", "RECHAZADO")
CODIGOS_DEL_SISTEMA = ("analista", "responsable", "administrador")  # los de la 0002 y la 0013
UUID_NUEVO = text("gen_random_uuid()")


def _valores_sql(valores: tuple[str, ...]) -> str:
    return ", ".join(f"'{valor}'" for valor in valores)


class Base(DeclarativeBase):
    pass


class Empresa(Base):
    __tablename__ = "empresas"
    __table_args__ = (
        CheckConstraint(
            "0 <= umbral_inferior AND umbral_inferior <= umbral_superior",
            name="ck_empresas_umbrales",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    nombre: Mapped[str] = mapped_column(String(200))
    # los de la lectura, en porcentaje de lo presupuestado (decisiones 47 y 104)
    umbral_superior: Mapped[Decimal] = mapped_column(Numeric(), server_default=text("100"))
    umbral_inferior: Mapped[Decimal] = mapped_column(Numeric(), server_default=text("90"))


class Area(Base):
    __tablename__ = "areas"
    # (empresa_id, id) es único para que el área superior y el área de un centro
    # se puedan amarrar a la misma empresa con una llave foránea compuesta.
    __table_args__ = (
        UniqueConstraint("empresa_id", "codigo"),
        UniqueConstraint("empresa_id", "nombre"),
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(
            ["empresa_id", "area_superior_id"], ["areas.empresa_id", "areas.id"]
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("empresas.id"))
    codigo: Mapped[str] = mapped_column(String(30))
    nombre: Mapped[str] = mapped_column(String(200))
    area_superior_id: Mapped[uuid.UUID | None]
    activa: Mapped[bool] = mapped_column(server_default=text("true"))


class Cuenta(Base):
    __tablename__ = "cuentas"
    __table_args__ = (
        ForeignKeyConstraint(
            ["empresa_id", "codigo_superior"], ["cuentas.empresa_id", "cuentas.codigo"]
        ),
        CheckConstraint(
            f"naturaleza IN ({_valores_sql(NATURALEZAS)})", name="ck_cuentas_naturaleza"
        ),
        Index("ix_cuentas_empresa_id_codigo_superior", "empresa_id", "codigo_superior"),
    )

    empresa_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("empresas.id"), primary_key=True)
    codigo: Mapped[str] = mapped_column(String(30), primary_key=True)
    nombre: Mapped[str] = mapped_column(String(200))
    codigo_superior: Mapped[str | None] = mapped_column(String(30))
    naturaleza: Mapped[str] = mapped_column(String(12))
    es_detalle: Mapped[bool]
    activa: Mapped[bool] = mapped_column(server_default=text("true"))


class Centro(Base):
    __tablename__ = "centros"
    __table_args__ = (
        ForeignKeyConstraint(
            ["empresa_id", "codigo_superior"], ["centros.empresa_id", "centros.codigo"]
        ),
        ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
        CheckConstraint(f"tipo IN ({_valores_sql(TIPOS_DE_CENTRO)})", name="ck_centros_tipo"),
        Index("ix_centros_empresa_id_area_id", "empresa_id", "area_id"),
    )

    empresa_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("empresas.id"), primary_key=True)
    codigo: Mapped[str] = mapped_column(String(30), primary_key=True)
    nombre: Mapped[str] = mapped_column(String(200))
    codigo_superior: Mapped[str | None] = mapped_column(String(30))
    tipo: Mapped[str] = mapped_column(String(15))
    area_id: Mapped[uuid.UUID]
    activo: Mapped[bool] = mapped_column(server_default=text("true"))


class Usuario(Base):
    __tablename__ = "usuarios"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    # la API lo guarda en minúsculas: CITEXT pediría habilitar la extensión en Azure
    email: Mapped[str] = mapped_column(String(320), unique=True)
    hash_password: Mapped[str] = mapped_column(Text)  # Argon2id, nunca la contraseña
    activo: Mapped[bool] = mapped_column(server_default=text("true"))


class Rol(Base):
    __tablename__ = "roles"
    # El código es único en su empresa y uno propio no repite uno del sistema (Jira MP-1).
    __table_args__ = (
        UniqueConstraint("empresa_id", "codigo"),
        Index(
            "ux_roles_codigo_del_sistema", "codigo", unique=True,
            postgresql_where=text("empresa_id IS NULL"),
        ),
        CheckConstraint(
            f"empresa_id IS NULL OR codigo NOT IN ({_valores_sql(CODIGOS_DEL_SISTEMA)})",
            name="ck_roles_codigo_propio",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    codigo: Mapped[str] = mapped_column(String(50))
    nombre: Mapped[str] = mapped_column(String(200))
    es_sistema: Mapped[bool] = mapped_column(server_default=text("false"))
    activo: Mapped[bool] = mapped_column(server_default=text("true"))
    # Su acceso lleva al menos un área; uno que no es por áreas no lleva y ve todas (131).
    por_areas: Mapped[bool] = mapped_column(server_default=text("false"))
    # Sin empresa, es del sistema y lo ven todas; si no, es solo de su empresa (Jira MP-1).
    empresa_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("empresas.id"), index=True)


class Permiso(Base):
    __tablename__ = "permisos"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    codigo: Mapped[str] = mapped_column(String(50), unique=True)
    nombre: Mapped[str] = mapped_column(String(200))
    descripcion: Mapped[str | None] = mapped_column(Text)


class RolPermiso(Base):
    __tablename__ = "roles_permisos"
    __table_args__ = (UniqueConstraint("rol_id", "permiso_id"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    rol_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("roles.id"))
    permiso_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("permisos.id"))


class Acceso(Base):
    """El rol de un usuario en una empresa: uno por usuario y empresa."""

    __tablename__ = "accesos"
    # (id, empresa_id) es único para que las áreas de un acceso sean de su misma empresa
    __table_args__ = (
        UniqueConstraint("usuario_id", "empresa_id"),
        UniqueConstraint("id", "empresa_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    usuario_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("usuarios.id"), index=True)
    empresa_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("empresas.id"), index=True)
    rol_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("roles.id"))
    activo: Mapped[bool] = mapped_column(server_default=text("true"))


class AccesoArea(Base):
    """Las áreas que ve un acceso; un acceso sin áreas ve todas (decisión 52)."""

    __tablename__ = "accesos_areas"
    __table_args__ = (
        UniqueConstraint("acceso_id", "area_id"),
        ForeignKeyConstraint(["acceso_id", "empresa_id"], ["accesos.id", "accesos.empresa_id"]),
        ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    acceso_id: Mapped[uuid.UUID]
    empresa_id: Mapped[uuid.UUID]
    area_id: Mapped[uuid.UUID]


class Sesion(Base):
    """Un refresh token revocable; el access token es un JWT que no se guarda."""

    __tablename__ = "sesiones"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    usuario_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("usuarios.id"), index=True)
    refresh_token_hash: Mapped[str] = mapped_column(Text)  # solo el hash, nunca el token
    emitido_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=text("now()")
    )
    expira_en: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    revocado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class Ejercicio(Base):
    """El año calendario del presupuesto de una empresa (decisión 55)."""

    __tablename__ = "ejercicios"
    # (empresa_id, id) es único para que sus líneas y sus períodos sean de su misma empresa
    __table_args__ = (
        UniqueConstraint("empresa_id", "anio"),
        UniqueConstraint("empresa_id", "id"),
        CheckConstraint("anio BETWEEN 2000 AND 2100", name="ck_ejercicios_anio"),
        CheckConstraint(
            f"estado IN ({_valores_sql(ESTADOS_DEL_EJERCICIO)})", name="ck_ejercicios_estado"
        ),
        # desde que se aprueba, el original ya no se edita (decisión 31)
        CheckConstraint(
            "(estado = 'APROBADO') = (aprobado_en IS NOT NULL)", name="ck_ejercicios_aprobacion"
        ),
        CheckConstraint(
            "ultimo_mes_cerrado BETWEEN 0 AND 12", name="ck_ejercicios_ultimo_mes_cerrado"
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("empresas.id"))
    anio: Mapped[int] = mapped_column(SmallInteger)
    estado: Mapped[str] = mapped_column(String(10), server_default=text("'BORRADOR'"))
    aprobado_por: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("usuarios.id"))
    aprobado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # los meses se cierran en orden (decisión 46): el mes abierto es el siguiente
    ultimo_mes_cerrado: Mapped[int] = mapped_column(SmallInteger, server_default=text("0"))


class Linea(Base):
    """Una línea de detalle del presupuesto de una cuenta (decisiones 6 y 29)."""

    __tablename__ = "lineas"
    __table_args__ = (
        # una línea repetida es un error (decisión 35)
        UniqueConstraint("ejercicio_id", "cuenta", "descripcion", "area_id"),
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
        ForeignKeyConstraint(
            ["empresa_id", "generico"], ["centros.empresa_id", "centros.codigo"]
        ),
        ForeignKeyConstraint(
            ["empresa_id", "creada_por_ajuste_id"], ["ajustes.empresa_id", "ajustes.id"]
        ),
        CheckConstraint("length(trim(descripcion)) > 0", name="ck_lineas_descripcion"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    ejercicio_id: Mapped[uuid.UUID]
    cuenta: Mapped[str] = mapped_column(String(30))
    descripcion: Mapped[str] = mapped_column(String(200))
    area_id: Mapped[uuid.UUID]  # el responsable
    generico: Mapped[str | None] = mapped_column(String(30))  # solo en un gasto compartido
    # el ajuste que la creó: su original cuenta como cero (decisión 114)
    creada_por_ajuste_id: Mapped[uuid.UUID | None]


class Monto(Base):
    """Lo presupuestado de una línea en un mes (decisión 56)."""

    __tablename__ = "montos"
    __table_args__ = (
        ForeignKeyConstraint(["empresa_id", "linea_id"], ["lineas.empresa_id", "lineas.id"]),
        CheckConstraint("mes BETWEEN 1 AND 12", name="ck_montos_mes"),
    )

    linea_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    mes: Mapped[int] = mapped_column(SmallInteger, primary_key=True)
    empresa_id: Mapped[uuid.UUID]
    monto: Mapped[Decimal] = mapped_column(Numeric(14, 2))


class Periodo(Base):
    """Un rango de meses seguidos con que la empresa agrupa su ejecución (decisiones 33 y 57)."""

    __tablename__ = "periodos"
    __table_args__ = (
        UniqueConstraint("ejercicio_id", "mes_desde"),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        CheckConstraint(
            "1 <= mes_desde AND mes_desde <= mes_hasta AND mes_hasta <= 12",
            name="ck_periodos_meses",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    ejercicio_id: Mapped[uuid.UUID]
    mes_desde: Mapped[int] = mapped_column(SmallInteger)
    mes_hasta: Mapped[int] = mapped_column(SmallInteger)


class Carga(Base):
    """Un archivo del real de un mes; uno nuevo deja al anterior reemplazado (41 y 69)."""

    __tablename__ = "cargas"
    __table_args__ = (
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        CheckConstraint("mes BETWEEN 1 AND 12", name="ck_cargas_mes"),
        CheckConstraint("ignoradas >= 0", name="ck_cargas_ignoradas"),
        Index(
            "ux_cargas_vigente", "ejercicio_id", "mes", unique=True,
            postgresql_where=text("reemplazada_en IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    ejercicio_id: Mapped[uuid.UUID]
    mes: Mapped[int] = mapped_column(SmallInteger)
    archivo: Mapped[str] = mapped_column(String(200))
    subido_por: Mapped[uuid.UUID] = mapped_column(ForeignKey("usuarios.id"))
    subido_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=text("now()")
    )
    ignoradas: Mapped[int] = mapped_column(Integer, server_default=text("0"))  # decisión 62
    reemplazada_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class MovimientoReal(Base):
    """Una línea válida del archivo del real, tal como vino (decisiones 68, 70 y 71)."""

    __tablename__ = "movimientos_reales"
    __table_args__ = (
        UniqueConstraint("carga_id", "fila"),
        ForeignKeyConstraint(["empresa_id", "carga_id"], ["cargas.empresa_id", "cargas.id"]),
        ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        CheckConstraint("fila >= 1", name="ck_movimientos_reales_fila"),
        CheckConstraint("debe >= 0 AND haber >= 0", name="ck_movimientos_reales_debe_y_haber"),
        # el monto lleva el signo del saldo natural, calculado al cargar (decisión 64)
        CheckConstraint(
            "monto IN (debe - haber, haber - debe)", name="ck_movimientos_reales_monto"
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    carga_id: Mapped[uuid.UUID]
    fila: Mapped[int] = mapped_column(Integer)
    comprobante: Mapped[str] = mapped_column(String(30))
    fecha: Mapped[date]
    descripcion: Mapped[str] = mapped_column(String(200))
    descripcion_linea: Mapped[str | None] = mapped_column(String(200))
    cuenta: Mapped[str] = mapped_column(String(30))
    centro: Mapped[str] = mapped_column(String(30))
    debe: Mapped[Decimal] = mapped_column(Numeric(14, 2))
    haber: Mapped[Decimal] = mapped_column(Numeric(14, 2))
    monto: Mapped[Decimal] = mapped_column(Numeric(14, 2))


class _Version:
    """Una versión de una regla o de una base: nada se sobrescribe (decisión 79)."""

    ejercicio_id: Mapped[uuid.UUID]
    mes_desde: Mapped[int] = mapped_column(SmallInteger)
    creada_por: Mapped[uuid.UUID] = mapped_column(ForeignKey("usuarios.id"))
    creada_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=text("now()")
    )
    reemplazada_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class BaseDeReparto(Base):
    """La lista de valores por destino con el nombre que le pone la empresa (decisión 44)."""

    __tablename__ = "bases"
    __table_args__ = (
        UniqueConstraint("empresa_id", "nombre"),
        UniqueConstraint("empresa_id", "id"),
        CheckConstraint("length(trim(nombre)) > 0", name="ck_bases_nombre"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("empresas.id"))
    nombre: Mapped[str] = mapped_column(String(100))


class VigenciaDeBase(_Version, Base):
    """Los valores de una base desde un mes de un ejercicio (decisiones 44 y 82)."""

    __tablename__ = "bases_vigencias"
    __table_args__ = (
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(["empresa_id", "base_id"], ["bases.empresa_id", "bases.id"]),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        CheckConstraint("mes_desde BETWEEN 1 AND 12", name="ck_bases_vigencias_mes_desde"),
        Index(
            "ux_bases_vigencias_vigente", "base_id", "ejercicio_id", "mes_desde", unique=True,
            postgresql_where=text("reemplazada_en IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    base_id: Mapped[uuid.UUID]


class ValorDeBase(Base):
    """El número de un destino en una vigencia de la base."""

    __tablename__ = "bases_valores"
    __table_args__ = (
        ForeignKeyConstraint(
            ["empresa_id", "vigencia_id"], ["bases_vigencias.empresa_id", "bases_vigencias.id"]
        ),
        ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        CheckConstraint("valor >= 0", name="ck_bases_valores_valor"),
    )

    vigencia_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    centro: Mapped[str] = mapped_column(String(30), primary_key=True)
    empresa_id: Mapped[uuid.UUID]
    valor: Mapped[Decimal] = mapped_column(Numeric())


class Regla(_Version, Base):
    """La regla de un gasto: un genérico y una cuenta, desde un mes (decisiones 16 y 42)."""

    __tablename__ = "reglas"
    __table_args__ = (
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        ForeignKeyConstraint(["empresa_id", "generico"], ["centros.empresa_id", "centros.codigo"]),
        ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        CheckConstraint("mes_desde BETWEEN 1 AND 12", name="ck_reglas_mes_desde"),
        Index(
            "ux_reglas_vigente", "ejercicio_id", "generico", "cuenta", "mes_desde", unique=True,
            postgresql_where=text("reemplazada_en IS NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    generico: Mapped[str] = mapped_column(String(30))
    cuenta: Mapped[str] = mapped_column(String(30))


class FijoDeRegla(Base):
    """El primer tramo: un monto por mes para un centro (decisiones 13 y 78)."""

    __tablename__ = "reglas_fijos"
    __table_args__ = (
        ForeignKeyConstraint(["empresa_id", "regla_id"], ["reglas.empresa_id", "reglas.id"]),
        ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        CheckConstraint("monto > 0", name="ck_reglas_fijos_monto"),
    )

    regla_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    centro: Mapped[str] = mapped_column(String(30), primary_key=True)
    empresa_id: Mapped[uuid.UUID]
    monto: Mapped[Decimal] = mapped_column(Numeric(14, 2))


class PedazoDeRegla(Base):
    """Una parte del resto: entero a un centro o por una base (decisiones 43 y 80)."""

    __tablename__ = "reglas_pedazos"
    __table_args__ = (
        UniqueConstraint("regla_id", "orden"),
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(["empresa_id", "regla_id"], ["reglas.empresa_id", "reglas.id"]),
        ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        ForeignKeyConstraint(["empresa_id", "base_id"], ["bases.empresa_id", "bases.id"]),
        CheckConstraint("orden >= 1", name="ck_reglas_pedazos_orden"),
        CheckConstraint(
            "porcentaje > 0 AND porcentaje <= 100", name="ck_reglas_pedazos_porcentaje"
        ),
        CheckConstraint(
            "(centro IS NOT NULL AND base_id IS NULL AND toda_la_base IS NULL) OR "
            "(centro IS NULL AND base_id IS NOT NULL AND toda_la_base IS NOT NULL)",
            name="ck_reglas_pedazos_destino",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    regla_id: Mapped[uuid.UUID]
    orden: Mapped[int] = mapped_column(SmallInteger)
    porcentaje: Mapped[Decimal] = mapped_column(Numeric())  # los decimales que necesite
    centro: Mapped[str | None] = mapped_column(String(30))
    base_id: Mapped[uuid.UUID | None]
    toda_la_base: Mapped[bool | None]


class DestinoDePedazo(Base):
    """Un destino de la base cuando el pedazo no usa toda la base (decisión 80)."""

    __tablename__ = "reglas_destinos"
    __table_args__ = (
        ForeignKeyConstraint(
            ["empresa_id", "pedazo_id"], ["reglas_pedazos.empresa_id", "reglas_pedazos.id"]
        ),
        ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
    )

    pedazo_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    centro: Mapped[str] = mapped_column(String(30), primary_key=True)
    empresa_id: Mapped[uuid.UUID]


class Cierre(Base):
    """Un mes cerrado: se cierra una vez, en orden, y no se reabre (decisiones 21 y 46)."""

    __tablename__ = "cierres"
    __table_args__ = (
        UniqueConstraint("ejercicio_id", "mes"),
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        CheckConstraint("mes BETWEEN 1 AND 12", name="ck_cierres_mes"),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    ejercicio_id: Mapped[uuid.UUID]
    mes: Mapped[int] = mapped_column(SmallInteger)
    cerrado_por: Mapped[uuid.UUID] = mapped_column(ForeignKey("usuarios.id"))
    cerrado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=text("now()")
    )


class FotoDelCierre(Base):
    """Una fila de la foto del cierre: lo que le tocó de una cuenta a un centro o a un área.

    Guarda el área del centro ese día, para que un cambio después no reescriba el mes (99).
    """

    __tablename__ = "cierres_foto"
    __table_args__ = (
        # un centro recibe la misma cuenta de dos genéricos: cada origen es su fila, y con
        # COALESCE una fila sin centro choca con otra igual
        Index(
            "ux_cierres_foto_fila", "cierre_id", "cuenta", "area_id",
            text("COALESCE(centro, '')"), text("COALESCE(origen, '')"),
            text("COALESCE(motivo, '')"), unique=True,
        ),
        ForeignKeyConstraint(["empresa_id", "cierre_id"], ["cierres.empresa_id", "cierres.id"]),
        ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
        ForeignKeyConstraint(["empresa_id", "centro"], ["centros.empresa_id", "centros.codigo"]),
        ForeignKeyConstraint(["empresa_id", "origen"], ["centros.empresa_id", "centros.codigo"]),
        CheckConstraint(f"destino IN ({_valores_sql(DESTINOS)})", name="ck_cierres_foto_destino"),
        CheckConstraint(
            f"motivo IS NULL OR (destino = 'CENTRALIZADO' AND motivo IN ({_valores_sql(MOTIVOS)}))",
            name="ck_cierres_foto_motivo",
        ),
        # sin centro solo va el presupuesto directo, que es del área
        CheckConstraint(
            "(centro IS NOT NULL AND origen IS NOT NULL) OR "
            "(centro IS NULL AND origen IS NULL AND destino = 'DIRECTO' AND real = 0)",
            name="ck_cierres_foto_centro",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    cierre_id: Mapped[uuid.UUID]
    cuenta: Mapped[str] = mapped_column(String(30))
    area_id: Mapped[uuid.UUID]
    centro: Mapped[str | None] = mapped_column(String(30))
    origen: Mapped[str | None] = mapped_column(String(30))  # donde cayó lo real, o el genérico
    destino: Mapped[str] = mapped_column(String(12))
    motivo: Mapped[str | None] = mapped_column(String(30))
    presupuesto: Mapped[Decimal] = mapped_column(Numeric(14, 2), server_default=text("0"))
    real: Mapped[Decimal] = mapped_column(Numeric(14, 2), server_default=text("0"))


class Ajuste(Base):
    """Un ajuste del presupuesto aprobado: no se edita ni se borra, se anula (115 a 117).

    Solo el aprobado cambia el vigente, y lo aprueba o lo rechaza otro usuario (decisión 116).
    """

    __tablename__ = "ajustes"
    __table_args__ = (
        UniqueConstraint("empresa_id", "id"),
        ForeignKeyConstraint(
            ["empresa_id", "ejercicio_id"], ["ejercicios.empresa_id", "ejercicios.id"]
        ),
        ForeignKeyConstraint(["empresa_id", "anula_id"], ["ajustes.empresa_id", "ajustes.id"]),
        CheckConstraint(f"tipo IN ({_valores_sql(TIPOS_DE_AJUSTE)})", name="ck_ajustes_tipo"),
        CheckConstraint(
            f"estado IN ({_valores_sql(ESTADOS_DEL_AJUSTE)})", name="ck_ajustes_estado"
        ),
        CheckConstraint("length(trim(motivo)) > 0", name="ck_ajustes_motivo"),
        CheckConstraint(
            "length(trim(motivo_del_rechazo)) > 0", name="ck_ajustes_motivo_del_rechazo"
        ),
        CheckConstraint(
            "(estado = 'APROBADO') = (aprobado_por IS NOT NULL)"
            " AND (aprobado_por IS NULL) = (aprobado_en IS NULL)",
            name="ck_ajustes_aprobado",
        ),
        CheckConstraint(
            "(estado = 'RECHAZADO') = (rechazado_por IS NOT NULL)"
            " AND (rechazado_por IS NULL) = (rechazado_en IS NULL)"
            " AND (rechazado_por IS NULL) = (motivo_del_rechazo IS NULL)",
            name="ck_ajustes_rechazado",
        ),
        CheckConstraint(
            "registrado_por <> aprobado_por AND registrado_por <> rechazado_por",
            name="ck_ajustes_cuatro_ojos",
        ),
        CheckConstraint("anula_id <> id", name="ck_ajustes_anula"),
        # un ajuste se anula una vez; si su anulación se rechaza, se puede otra (decisión 115)
        Index(
            "ux_ajustes_anulacion", "anula_id", unique=True,
            postgresql_where=text("estado <> 'RECHAZADO'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, server_default=UUID_NUEVO)
    empresa_id: Mapped[uuid.UUID]
    ejercicio_id: Mapped[uuid.UUID]
    tipo: Mapped[str] = mapped_column(String(10))
    estado: Mapped[str] = mapped_column(String(10), server_default=text("'PENDIENTE'"))
    motivo: Mapped[str] = mapped_column(String(500))
    registrado_por: Mapped[uuid.UUID] = mapped_column(ForeignKey("usuarios.id"))
    registrado_en: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=text("now()")
    )
    aprobado_por: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("usuarios.id"))
    aprobado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    rechazado_por: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("usuarios.id"))
    rechazado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    motivo_del_rechazo: Mapped[str | None] = mapped_column(String(500))
    anula_id: Mapped[uuid.UUID | None]  # el ajuste que este deshace al revés


class MovimientoDeAjuste(Base):
    """Lo que un ajuste sube o baja de una línea en un mes (decisión 117)."""

    __tablename__ = "ajustes_movimientos"
    __table_args__ = (
        ForeignKeyConstraint(["empresa_id", "ajuste_id"], ["ajustes.empresa_id", "ajustes.id"]),
        ForeignKeyConstraint(["empresa_id", "linea_id"], ["lineas.empresa_id", "lineas.id"]),
        ForeignKeyConstraint(["empresa_id", "cuenta"], ["cuentas.empresa_id", "cuentas.codigo"]),
        ForeignKeyConstraint(["empresa_id", "area_id"], ["areas.empresa_id", "areas.id"]),
        ForeignKeyConstraint(
            ["empresa_id", "generico"], ["centros.empresa_id", "centros.codigo"]
        ),
        CheckConstraint("orden >= 1", name="ck_ajustes_movimientos_orden"),
        CheckConstraint("mes BETWEEN 1 AND 12", name="ck_ajustes_movimientos_mes"),
        CheckConstraint(
            "linea_id IS NOT NULL OR cuenta IS NOT NULL", name="ck_ajustes_movimientos_linea"
        ),
        CheckConstraint(
            "(cuenta IS NULL) = (descripcion IS NULL) AND (cuenta IS NULL) = (area_id IS NULL)"
            " AND (generico IS NULL OR cuenta IS NOT NULL)",
            name="ck_ajustes_movimientos_propuesta",
        ),
    )

    ajuste_id: Mapped[uuid.UUID] = mapped_column(primary_key=True)
    orden: Mapped[int] = mapped_column(SmallInteger, primary_key=True)
    empresa_id: Mapped[uuid.UUID]
    linea_id: Mapped[uuid.UUID | None]  # sin línea, propone una nueva que nace al aprobar (114)
    mes: Mapped[int] = mapped_column(SmallInteger)
    monto: Mapped[Decimal] = mapped_column(Numeric(14, 2))  # positivo sube y negativo baja
    cuenta: Mapped[str | None] = mapped_column(String(30))  # la línea propuesta, si hay
    descripcion: Mapped[str | None] = mapped_column(String(200))
    area_id: Mapped[uuid.UUID | None]
    generico: Mapped[str | None] = mapped_column(String(30))
