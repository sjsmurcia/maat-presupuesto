import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/acceso/datos/empresa_con_acceso.dart';

final accesoApiProvider = Provider<AccesoApi>(
  (ref) => AccesoApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de acceso. Un 401 sube como `ErrorDeApi`, sin tocarlo:
/// su mensaje es el que la pantalla muestra tal cual. Las rutas van sin
/// `/api`, que es parte de la URL base.
class AccesoApi {
  const AccesoApi(this._cliente);

  final ClienteHttp _cliente;

  /// Devuelve el token de acceso. El de refresco llega en una cookie
  /// HttpOnly que solo maneja el navegador (D54).
  Future<String> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    final respuesta = await _cliente.enviar(
      '/auth/login',
      cuerpo: {'email': correo, 'password': contrasena},
    );
    final json = respuesta! as Map<String, Object?>;
    return json['access_token']! as String;
  }

  /// Renueva la sesión con la cookie del refresco: null si no hay (D54).
  Future<SesionRenovada?> renovarSesion() => _cliente.renovarSesion();

  /// Revoca la sesión y borra la cookie del refresco (D54).
  Future<void> cerrarSesion() async {
    await _cliente.enviar('/auth/logout');
  }

  /// Cambia la contraseña con la actual. La API cierra las sesiones de los
  /// otros navegadores y deja abierta la de este.
  Future<void> cambiarContrasena({
    required String actual,
    required String nueva,
  }) async {
    await _cliente.enviar(
      '/auth/password',
      cuerpo: {'actual': actual, 'nueva': nueva},
    );
  }

  /// Crea una empresa con su nombre, y quien la crea queda como su
  /// administrador (D135). Vuelve como una más de la lista.
  Future<EmpresaConAcceso> crearEmpresa(String nombre) async {
    final respuesta = await _cliente.enviar(
      '/empresas',
      cuerpo: {'nombre': nombre},
    );
    return EmpresaConAcceso.desdeJson(respuesta! as Map<String, Object?>);
  }

  /// Las empresas a las que el usuario tiene acceso: la base no deja ver
  /// otras (D24).
  Future<List<EmpresaConAcceso>> listarEmpresas() async {
    final respuesta = await _cliente.obtener('/empresas');
    return [
      for (final fila in respuesta! as List<Object?>)
        EmpresaConAcceso.desdeJson(fila! as Map<String, Object?>),
    ];
  }
}
