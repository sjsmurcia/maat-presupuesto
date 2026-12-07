"""Los usuarios de una empresa los administra quien tiene usuarios.editar (decisiones 30 y 52)."""

from typing import Any

import pytest
from fastapi.testclient import TestClient
from httpx import Response
from sqlalchemy import Engine

from backend.seguridad import verificar_password
from tests.api.datos_de_prueba import (
    ADMINISTRACION,
    ANALISTA,
    AREA_D,
    CORREO_NUEVO,
    EMPRESA_C,
    EMPRESA_D,
    HASHER,
    NOMINA,
    PASSWORD,
    RESPONSABLE,
    ROL_DE_C,
    ROL_DE_D,
    SEGUNDO_ANALISTA,
    crear_rol_propio,
    encabezado_de,
    ejecutar_sql,
    sembrar_un_responsable_en_c,
)

RUTA_C = f"/api/empresas/{EMPRESA_C}/usuarios"
INICIAL = "dieciseis-letras"  # noqa: S105  el largo mínimo justo
ULTIMO_QUE_ADMINISTRA = (
    "Es el último que administra los usuarios de esta empresa: dale el permiso a otro antes"
)


def _roles(motor: Engine) -> dict[str, dict[str, str]]:
    """El id, el código y el nombre de los dos roles de la v1, como los devuelve la API."""
    with motor.connect() as conexion:
        filas = conexion.exec_driver_sql("SELECT id, codigo, nombre FROM roles").all()
    return {
        codigo: {"id": str(id_), "codigo": codigo, "nombre": nombre}
        for id_, codigo, nombre in filas
    }


def _listar(cliente: TestClient) -> list[dict[str, Any]]:
    return cliente.get(RUTA_C, headers=encabezado_de(ANALISTA)).json()


def test_listar_usuarios_trae_los_de_la_empresa_con_su_rol_y_sus_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable entra a C con Administración; a D entra solo él
    sembrar_un_responsable_en_c(motor)
    roles = _roles(motor)
    # Act
    usuarios = _listar(cliente)
    # Assert
    assert usuarios == [
        {"id": str(ANALISTA), "email": "analista@ejemplo.edu", "rol": roles["analista"],
         "areas": None, "activo": True},
        {"id": str(RESPONSABLE), "email": "responsable@ejemplo.edu", "rol": roles["responsable"],
         "areas": [str(ADMINISTRACION)], "activo": True},
        {"id": str(SEGUNDO_ANALISTA), "email": "segundo@ejemplo.edu", "rol": roles["analista"],
         "areas": None, "activo": True},
    ]


def test_listar_usuarios_con_un_acceso_inactivo_lo_trae_inactivo(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    ejecutar_sql(
        motor, "UPDATE accesos SET activo = false WHERE usuario_id = :s", s=SEGUNDO_ANALISTA
    )
    # Act
    usuarios = _listar(cliente)
    # Assert
    assert [(u["email"], u["activo"]) for u in usuarios] == [
        ("analista@ejemplo.edu", True), ("segundo@ejemplo.edu", False)
    ]


def test_listar_usuarios_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_D}/usuarios", headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403
    assert respuesta.json() == {"mensaje": "Te falta el permiso usuarios.editar en esta empresa"}


def test_listar_usuarios_de_una_empresa_sin_acceso_devuelve_404(cliente: TestClient) -> None:
    # Act: el analista de C no entra a D
    respuesta = cliente.get(
        f"/api/empresas/{EMPRESA_D}/usuarios", headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.status_code == 404


def _cambiar(
    cliente: TestClient, motor: Engine, usuario: object, rol: str, areas: list[object]
) -> Response:
    """El analista le cambia a un usuario de C el rol (por su código) y las áreas."""
    cuerpo = {"rol_id": _roles(motor)[rol]["id"], "areas": [str(area) for area in areas]}
    return cliente.patch(f"{RUTA_C}/{usuario}", json=cuerpo, headers=encabezado_de(ANALISTA))


def _usuario(cliente: TestClient, usuario: object) -> dict[str, Any]:
    return next(u for u in _listar(cliente) if u["id"] == str(usuario))


def test_cambiar_rol_de_analista_a_responsable_le_pone_sus_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = _cambiar(cliente, motor, SEGUNDO_ANALISTA, "responsable", [NOMINA])
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == _usuario(cliente, SEGUNDO_ANALISTA)
    assert (respuesta.json()["rol"]["codigo"], respuesta.json()["areas"]) == (
        "responsable", [str(NOMINA)]
    )


def test_cambiar_areas_quita_las_que_salen_y_agrega_las_que_entran(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable ve Administración
    sembrar_un_responsable_en_c(motor)
    # Act
    _cambiar(cliente, motor, RESPONSABLE, "responsable", [NOMINA])
    # Assert
    assert _usuario(cliente, RESPONSABLE)["areas"] == [str(NOMINA)]


def _dejar_al_analista_como_el_ultimo_que_administra(motor: Engine) -> None:
    ejecutar_sql(
        motor, "UPDATE accesos SET activo = false WHERE usuario_id = :s", s=SEGUNDO_ANALISTA
    )


def test_cambiar_el_rol_del_ultimo_que_administra_devuelve_409_y_no_cambia_nada(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    _dejar_al_analista_como_el_ultimo_que_administra(motor)
    antes = _listar(cliente)
    # Act: se pasa a sí mismo a responsable
    respuesta = _cambiar(cliente, motor, ANALISTA, "responsable", [NOMINA])
    # Assert: complemento de la decisión 131
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": ULTIMO_QUE_ADMINISTRA}
    assert _listar(cliente) == antes


def test_cambiar_al_ultimo_que_administra_a_un_rol_que_administra_lo_deja(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    _dejar_al_analista_como_el_ultimo_que_administra(motor)
    # Act
    respuesta = _cambiar(cliente, motor, ANALISTA, "analista", [])
    # Assert
    assert respuesta.status_code == 200


def test_cambiar_el_rol_propio_con_otro_que_administra_lo_cambia(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el segundo analista también administra C
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = _cambiar(cliente, motor, ANALISTA, "responsable", [NOMINA])
    # Assert
    assert (respuesta.status_code, respuesta.json()["rol"]["codigo"]) == (200, "responsable")


def test_cambiar_rol_de_responsable_a_analista_le_quita_las_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    # Act
    _cambiar(cliente, motor, RESPONSABLE, "analista", [])
    # Assert: sin áreas ve todas (decisión 52)
    usuario = _usuario(cliente, RESPONSABLE)
    assert (usuario["rol"]["codigo"], usuario["areas"]) == ("analista", None)


@pytest.mark.parametrize(
    ("rol", "areas", "mensaje"),
    [
        ("responsable", [], "El rol Responsable de área es por áreas: elige al menos un área"),
        ("analista", [NOMINA],
         "El rol Analista de presupuesto ve todas las áreas: no lleva áreas"),
        ("responsable", [AREA_D], f"El área {AREA_D} no es de esta empresa"),
    ],
)
def test_cambiar_rol_y_areas_que_no_van_devuelve_422_y_no_cambia_nada(
    cliente: TestClient, motor: Engine, rol: str, areas: list[object], mensaje: str
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    antes = _usuario(cliente, RESPONSABLE)
    # Act
    respuesta = _cambiar(cliente, motor, RESPONSABLE, rol, areas)
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": mensaje}
    assert _usuario(cliente, RESPONSABLE) == antes


def test_cambiar_a_un_rol_que_no_existe_devuelve_422(cliente: TestClient) -> None:
    # Act: el id de una empresa no es el de un rol
    cuerpo = {"rol_id": str(EMPRESA_C), "areas": []}
    respuesta = cliente.patch(
        f"{RUTA_C}/{SEGUNDO_ANALISTA}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": f"No existe el rol {EMPRESA_C}"}


def _cambiar_al_segundo_analista_a(cliente: TestClient, rol_id: object) -> Response:
    cuerpo = {"rol_id": str(rol_id), "areas": []}
    return cliente.patch(
        f"{RUTA_C}/{SEGUNDO_ANALISTA}", json=cuerpo, headers=encabezado_de(ANALISTA)
    )


def test_cambiar_a_un_rol_propio_de_la_empresa_lo_cambia(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: un rol que creó C (Jira MP-1, comentario 10379)
    crear_rol_propio(motor, ROL_DE_C, EMPRESA_C, "Auditor de C", "tablero.ver")
    # Act
    respuesta = _cambiar_al_segundo_analista_a(cliente, ROL_DE_C)
    # Assert
    assert respuesta.status_code == 200
    assert _usuario(cliente, SEGUNDO_ANALISTA)["rol"] == {
        "id": str(ROL_DE_C), "codigo": "auditor_de_c", "nombre": "Auditor de C"
    }


def test_cambiar_a_un_rol_propio_de_otra_empresa_devuelve_422(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: un rol que creó D, que desde C no se ve
    crear_rol_propio(motor, ROL_DE_D, EMPRESA_D, "Auditor de D", "tablero.ver")
    # Act
    respuesta = _cambiar_al_segundo_analista_a(cliente, ROL_DE_D)
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {"mensaje": f"No existe el rol {ROL_DE_D}"}


def test_cambiar_a_un_usuario_sin_acceso_a_la_empresa_devuelve_404(
    cliente: TestClient, motor: Engine
) -> None:
    # Act: el responsable entra a D, no a C
    respuesta = _cambiar(cliente, motor, RESPONSABLE, "analista", [])
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el usuario {RESPONSABLE} en esta empresa"}


def test_cambiar_sin_usuarios_editar_devuelve_403(cliente: TestClient, motor: Engine) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    cuerpo = {"rol_id": _roles(motor)["analista"]["id"], "areas": []}
    respuesta = cliente.patch(
        f"/api/empresas/{EMPRESA_D}/usuarios/{RESPONSABLE}",
        json=cuerpo, headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    assert respuesta.status_code == 403


def _dar_de_alta(
    cliente: TestClient, motor: Engine, email: str, rol: str = "analista",
    areas: list[object] | None = None, password: str = INICIAL,
) -> Response:
    """El analista da de alta en C un correo con su contraseña inicial, su rol y sus áreas."""
    cuerpo = {
        "email": email, "password": password, "rol_id": _roles(motor)[rol]["id"],
        "areas": [str(area) for area in areas or []],
    }
    return cliente.post(RUTA_C, json=cuerpo, headers=encabezado_de(ANALISTA))


def _hash_de(motor: Engine, email: str) -> str | None:
    with motor.connect() as conexion:
        return conexion.exec_driver_sql(
            "SELECT hash_password FROM usuarios WHERE email = %(m)s", {"m": email}
        ).scalar()


def test_dar_de_alta_un_correo_nuevo_crea_su_cuenta_con_la_contrasena_inicial(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    # Act: el correo llega con mayúsculas y espacios
    correo = f" {CORREO_NUEVO.upper()} "
    respuesta = _dar_de_alta(cliente, motor, correo, "responsable", [NOMINA])
    # Assert
    assert respuesta.status_code == 201
    nuevo = respuesta.json()
    assert nuevo == {**_usuario(cliente, nuevo["id"]), "ya_tenia_cuenta": False}
    assert (nuevo["email"], nuevo["rol"]["codigo"], nuevo["areas"]) == (
        CORREO_NUEVO, "responsable", [str(NOMINA)]
    )
    hash_nuevo = _hash_de(motor, CORREO_NUEVO)
    assert hash_nuevo is not None
    assert verificar_password(HASHER, INICIAL, hash_nuevo)[0]


def test_dar_de_alta_un_correo_de_otra_empresa_le_da_el_acceso_sin_tocar_su_contrasena(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable entra solo a D
    antes = _hash_de(motor, "responsable@ejemplo.edu")
    # Act
    respuesta = _dar_de_alta(cliente, motor, "responsable@ejemplo.edu")
    # Assert: sigue entrando con la suya (decisión 131)
    assert respuesta.status_code == 201
    assert (respuesta.json()["id"], respuesta.json()["ya_tenia_cuenta"]) == (
        str(RESPONSABLE), True
    )
    assert _usuario(cliente, RESPONSABLE)["rol"]["codigo"] == "analista"
    assert _hash_de(motor, "responsable@ejemplo.edu") == antes
    assert verificar_password(HASHER, PASSWORD, antes or "")[0]


@pytest.mark.parametrize(
    ("activo", "mensaje"),
    [
        (True, "segundo@ejemplo.edu ya tiene acceso a esta empresa"),
        (
            False,
            "segundo@ejemplo.edu tiene el acceso inactivo en esta empresa: "
            "reactívalo desde su fila",
        ),
    ],
)
def test_dar_de_alta_un_correo_que_ya_entra_a_la_empresa_devuelve_409(
    cliente: TestClient, motor: Engine, activo: bool, mensaje: str
) -> None:
    # Arrange
    sembrar_un_responsable_en_c(motor)
    ejecutar_sql(
        motor, "UPDATE accesos SET activo = :a WHERE usuario_id = :s",
        a=activo, s=SEGUNDO_ANALISTA,
    )
    antes = _listar(cliente)
    # Act
    respuesta = _dar_de_alta(cliente, motor, "segundo@ejemplo.edu", "responsable", [NOMINA])
    # Assert
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": mensaje}
    assert _listar(cliente) == antes


def test_dar_de_alta_con_una_contrasena_corta_devuelve_422_y_no_crea_nada(
    cliente: TestClient, motor: Engine
) -> None:
    # Act: quince caracteres, uno menos que el mínimo
    respuesta = _dar_de_alta(cliente, motor, CORREO_NUEVO, password=INICIAL[:-1])
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {
        "mensaje": "La contraseña inicial necesita 16 caracteres o más."
    }
    assert _hash_de(motor, CORREO_NUEVO) is None


def test_dar_de_alta_con_un_rol_por_areas_sin_areas_devuelve_422_y_no_crea_nada(
    cliente: TestClient, motor: Engine
) -> None:
    # Act
    respuesta = _dar_de_alta(cliente, motor, CORREO_NUEVO, "responsable", [])
    # Assert
    assert respuesta.status_code == 422
    assert respuesta.json() == {
        "mensaje": "El rol Responsable de área es por áreas: elige al menos un área"
    }
    assert _hash_de(motor, CORREO_NUEVO) is None


def test_dar_de_alta_sin_usuarios_editar_devuelve_403(cliente: TestClient, motor: Engine) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    cuerpo = {"email": CORREO_NUEVO, "password": INICIAL,
              "rol_id": _roles(motor)["analista"]["id"], "areas": []}
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/usuarios", json=cuerpo, headers=encabezado_de(RESPONSABLE)
    )
    # Assert
    assert respuesta.status_code == 403
    assert _hash_de(motor, CORREO_NUEVO) is None


def _inactivar(cliente: TestClient, usuario: object) -> Response:
    """El analista inactiva el acceso a C de un usuario."""
    return cliente.post(f"{RUTA_C}/{usuario}/inactivar", headers=encabezado_de(ANALISTA))


def test_inactivar_deja_el_acceso_inactivo_con_su_rol_y_sus_areas(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable entra a C con Administración
    sembrar_un_responsable_en_c(motor)
    # Act
    respuesta = _inactivar(cliente, RESPONSABLE)
    # Assert
    assert respuesta.status_code == 200
    assert respuesta.json() == _usuario(cliente, RESPONSABLE)
    assert (respuesta.json()["activo"], respuesta.json()["areas"]) == (
        False, [str(ADMINISTRACION)]
    )


def test_inactivar_el_acceso_propio_con_otro_que_administra_lo_inactiva(
    cliente: TestClient,
) -> None:
    # Act: el segundo analista también administra C
    respuesta = _inactivar(cliente, ANALISTA)
    # Assert
    assert (respuesta.status_code, respuesta.json()["activo"]) == (200, False)


def test_inactivar_al_ultimo_que_administra_devuelve_409_y_no_cambia_nada(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange
    _dejar_al_analista_como_el_ultimo_que_administra(motor)
    antes = _listar(cliente)
    # Act
    respuesta = _inactivar(cliente, ANALISTA)
    # Assert: complemento de la decisión 131
    assert respuesta.status_code == 409
    assert respuesta.json() == {"mensaje": ULTIMO_QUE_ADMINISTRA}
    assert _listar(cliente) == antes


def test_inactivar_a_un_usuario_sin_acceso_a_la_empresa_devuelve_404(
    cliente: TestClient,
) -> None:
    # Act: el responsable entra a D, no a C
    respuesta = _inactivar(cliente, RESPONSABLE)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el usuario {RESPONSABLE} en esta empresa"}


def test_inactivar_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/usuarios/{RESPONSABLE}/inactivar",
        headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    assert respuesta.status_code == 403


def _reactivar(cliente: TestClient, usuario: object) -> Response:
    """El analista reactiva el acceso a C de un usuario."""
    return cliente.post(f"{RUTA_C}/{usuario}/reactivar", headers=encabezado_de(ANALISTA))


def test_reactivar_devuelve_el_acceso_con_el_rol_y_las_areas_que_tenia(
    cliente: TestClient, motor: Engine
) -> None:
    # Arrange: el responsable entra a C con Administración, y se inactiva
    sembrar_un_responsable_en_c(motor)
    _inactivar(cliente, RESPONSABLE)
    # Act
    respuesta = _reactivar(cliente, RESPONSABLE)
    # Assert: complemento de la decisión 131
    assert respuesta.status_code == 200
    assert respuesta.json() == _usuario(cliente, RESPONSABLE)
    assert (
        respuesta.json()["activo"], respuesta.json()["rol"]["codigo"], respuesta.json()["areas"]
    ) == (True, "responsable", [str(ADMINISTRACION)])


def test_reactivar_un_acceso_activo_lo_deja_activo(cliente: TestClient) -> None:
    # Act
    respuesta = _reactivar(cliente, SEGUNDO_ANALISTA)
    # Assert
    assert (respuesta.status_code, respuesta.json()["activo"]) == (200, True)


def test_reactivar_a_un_usuario_sin_acceso_a_la_empresa_devuelve_404(
    cliente: TestClient,
) -> None:
    # Act: el responsable entra a D, no a C
    respuesta = _reactivar(cliente, RESPONSABLE)
    # Assert
    assert respuesta.status_code == 404
    assert respuesta.json() == {"mensaje": f"No existe el usuario {RESPONSABLE} en esta empresa"}


def test_reactivar_sin_usuarios_editar_devuelve_403(cliente: TestClient) -> None:
    # Act: el responsable entra a D, pero no administra sus usuarios
    respuesta = cliente.post(
        f"/api/empresas/{EMPRESA_D}/usuarios/{RESPONSABLE}/reactivar",
        headers=encabezado_de(RESPONSABLE),
    )
    # Assert
    assert respuesta.status_code == 403
