import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/navegador/navegador.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';
import 'package:maat_presupuesto/features/bases/datos/ejemplos_bases.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejemplos_reportes.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';

/// El modo del cliente, que se pasa con `--dart-define=MP_CLIENTE=falso`.
/// El build de Vercel nunca lo pasa, así que el sitio siempre usa la API.
const _modoCliente = String.fromEnvironment('MP_CLIENTE');

/// El cliente HTTP que usa toda la app. Los tests lo reemplazan por
/// `overrides`, porque en un test `Uri.base` no es una página.
final clienteHttpProvider = Provider<ClienteHttp>(
  (ref) => elegirClienteHttp(
    _modoCliente,
    '${Uri.base.origin}/api',
    token: () => ref.read(sesionProvider)?.token,
    guardarToken: (nuevo) => _guardarToken(ref, nuevo),
  ),
);

/// El token del refresco sigue en la misma sesión; sin token, terminó.
void _guardarToken(Ref ref, String? nuevo) {
  final sesion = ref.read(sesionProvider.notifier);
  nuevo == null ? sesion.cerrar() : sesion.renovarToken(nuevo);
}

/// Los ejemplos de todas las funcionalidades. Cada una llena el suyo, así
/// que una pantalla nueva no toca esta lista. Es `final` porque los del
/// presupuesto arman sus 12 meses con una función.
final List<Map<String, Object?>> _ejemplos = [
  ejemplosAcceso,
  ejemplosCuentas,
  ejemplosCentros,
  ejemplosReglas,
  ejemplosBases,
  ejemplosPresupuesto,
  ejemplosReal,
  ejemplosCierre,
  ejemplosTablero,
  ejemplosReportes,
  ejemplosUsuarios,
];

/// Con `falso`, el adaptador falso con los ejemplos de cada funcionalidad,
/// para correr la app sin la API; con cualquier otro modo, la API real
/// (D48), que recibe el token de la sesión y renueva en turno con las otras
/// pestañas (D129).
ClienteHttp elegirClienteHttp(
  String modo,
  String urlBase, {
  LeerToken? token,
  GuardarToken? guardarToken,
}) => modo == 'falso'
    ? ClienteHttpFalso({for (final ejemplos in _ejemplos) ...ejemplos})
    : ClienteHttpDio(
        urlBase,
        token: token,
        guardarToken: guardarToken,
        enTurno: enTurnoEntrePestanas,
      );
