import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _permisosDelAnalista = [
  'catalogo.editar',
  'cierre.ejecutar',
  'presupuesto.ajustar',
  'presupuesto.aprobar',
  'presupuesto.editar',
  'presupuesto.ver',
  'real.cargar',
  'reglas.editar',
  'reportes.ver',
  'tablero.ver',
  'usuarios.editar',
];

/// La empresa demo como la manda `GET /empresas`: el analista entra como
/// analista y ve todas las áreas (D52).
const Map<String, Object?> empresaDemoDeEjemplo = {
  'id': idEmpresaDemo,
  'nombre': 'Empresa Demo',
  'rol': {'codigo': 'analista', 'nombre': 'Analista de presupuesto'},
  'permisos': _permisosDelAnalista,
  'areas': null,
  'ejercicio_actual': anioDemo,
  'mes_abierto': mesAbiertoDemo,
  'estado_presupuesto': 'APROBADO',
};

/// Las respuestas de ejemplo del acceso para `MP_CLIENTE=falso`, con un
/// token ficticio. El login entra con cualquier correo y contraseña salvo
/// `incorrecta`, y entra a la empresa demo como analista (D52). Cambiar la
/// contraseña y crear una empresa siempre funcionan, pero la lista de
/// empresas no cambia.
const ejemplosAcceso = <String, Object?>{
  '/auth/login': _responderLogin,
  '/auth/logout': null,
  '/auth/password': null,
  '/empresas': _listarOCrear,
};

/// El falso responde por ruta: el GET no manda cuerpo y lee la lista; el
/// POST manda el nombre de la empresa nueva, que vuelve sin ejercicio y con
/// quien la creó como su administrador (D135).
Object _listarOCrear(Object? cuerpo) => switch (cuerpo) {
  null => const [empresaDemoDeEjemplo],
  {'nombre': final String nombre} => {
    'id': 'emp-nueva',
    'nombre': nombre,
    'rol': {'codigo': 'administrador', 'nombre': 'Administrador'},
    'permisos': [..._permisosDelAnalista, 'empresas.crear']..sort(),
    'areas': null,
    'ejercicio_actual': null,
    'mes_abierto': null,
    'estado_presupuesto': null,
  },
  _ => throw ArgumentError.value(cuerpo, 'cuerpo'),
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
