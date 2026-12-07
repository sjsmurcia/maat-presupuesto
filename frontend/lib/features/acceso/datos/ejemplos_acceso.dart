import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo del acceso para `MP_CLIENTE=falso`, con un
/// token ficticio. El login entra con cualquier correo y contraseña salvo
/// `incorrecta`, y entra a la empresa demo como analista (D52). Cambiar la
/// contraseña siempre funciona.
const ejemplosAcceso = <String, Object?>{
  '/auth/login': _responderLogin,
  '/auth/logout': null,
  '/auth/password': null,
  '/empresas': [
    {
      'id': idEmpresaDemo,
      'nombre': 'Empresa Demo',
      'rol': {'codigo': 'analista', 'nombre': 'Analista de presupuesto'},
      'permisos': [
        'catalogo.editar',
        'cierre.ejecutar',
        'presupuesto.ajustar',
        'presupuesto.aprobar',
        'presupuesto.editar',
        'presupuesto.ver',
        'real.cargar',
        'reglas.editar',
        'tablero.ver',
        'usuarios.editar',
      ],
      'areas': null,
      'ejercicio_actual': anioDemo,
      'mes_abierto': mesAbiertoDemo,
      'estado_presupuesto': 'APROBADO',
    },
  ],
};

/// `incorrecta` es la contraseña de ejemplo que da el 401 de la API (D51),
/// para ver la franja de error sin la API.
Object _responderLogin(Object? cuerpo) {
  final contrasena = (cuerpo! as Map)['password'];
  return contrasena == 'incorrecta'
      ? const ErrorDeApi(
          401,
          'El correo o la contraseña no coinciden. Revisa los dos y vuelve a '
          'intentarlo.',
        )
      : const {
          'access_token': 'tk-demo',
          'token_type': 'bearer',
          'expires_in': 900,
        };
}
