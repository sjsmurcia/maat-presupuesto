import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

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
  ),
);

/// Con `falso`, el adaptador falso con los ejemplos de cada funcionalidad,
/// para correr la app sin la API; con cualquier otro modo, la API real
/// (D48), que recibe el token de la sesión.
ClienteHttp elegirClienteHttp(
  String modo,
  String urlBase, {
  LeerToken? token,
}) => modo == 'falso'
    ? ClienteHttpFalso({...ejemplosAcceso})
    : ClienteHttpDio(urlBase, token: token);
