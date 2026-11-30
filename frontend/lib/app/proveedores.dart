import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';

/// El cliente HTTP que usa toda la app: la API real, que está en el mismo
/// dominio que el sitio (D48). Los tests lo reemplazan con un
/// `ClienteHttpFalso` por `overrides`, porque en un test `Uri.base` no es
/// una página.
final clienteHttpProvider = Provider<ClienteHttp>(
  (ref) => ClienteHttpDio('${Uri.base.origin}/api'),
);
