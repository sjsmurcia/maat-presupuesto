import 'dart:typed_data';

import 'package:maat_presupuesto/core/http/cliente_http.dart';

typedef RespuestaSegunCuerpo = Object? Function(Object? cuerpo);

/// El adaptador falso: responde con datos de ejemplo guardados por ruta.
///
/// Sirve para trabajar mientras no hay API y para los widget tests. Una
/// ruta que no tiene respuesta falla como la API: con un 404. Una respuesta
/// que es un `ErrorDeApi` se lanza, para simular un 401 o un 422. Una
/// respuesta que es una `RespuestaSegunCuerpo` se arma con lo enviado, para
/// que una misma ruta pueda responder bien o con un error.
class ClienteHttpFalso implements ClienteHttp {
  ClienteHttpFalso(this._respuestas);

  final Map<String, Object?> _respuestas;

  /// Lo que se envió, en orden, para que un test lo pueda revisar.
  final List<({String metodo, String ruta, Object? cuerpo})> enviados = [];

  /// Las rutas que se leyeron, en orden, para probar que algo no se pidió.
  final List<String> leidas = [];

  @override
  Future<Object?> obtener(
    String ruta, {
    Map<String, String> parametros = const {},
  }) async {
    leidas.add(ruta);
    return _respuestaDe(ruta);
  }

  @override
  Future<Object?> enviar(String ruta, {Object? cuerpo}) async =>
      _registrar('POST', ruta, cuerpo);

  @override
  Future<Object?> actualizar(String ruta, {Object? cuerpo}) async =>
      _registrar('PATCH', ruta, cuerpo);

  @override
  Future<Object?> reemplazar(String ruta, {Object? cuerpo}) async =>
      _registrar('PUT', ruta, cuerpo);

  @override
  Future<Object?> borrar(String ruta) async => _registrar('DELETE', ruta, null);

  /// Guarda el nombre del archivo y los campos, no los bytes: es lo que un
  /// test necesita revisar.
  @override
  Future<Object?> subirArchivo(
    String ruta, {
    required String nombre,
    required List<int> bytes,
    Map<String, String> campos = const {},
  }) async => _registrar('POST', ruta, {...campos, 'archivo': nombre});

  /// El ejemplo de la ruta son los bytes del archivo.
  @override
  Future<Uint8List> descargar(String ruta) async {
    leidas.add(ruta);
    return Uint8List.fromList(_respuestaDe(ruta)! as List<int>);
  }

  /// Con `/auth/refresh` entre los ejemplos, la sesión se renueva con su token
  /// y su correo; sin él no hay sesión, como en un navegador sin la cookie.
  @override
  Future<SesionRenovada?> renovarSesion() async =>
      switch (_respuestas['/auth/refresh']) {
        {'access_token': final String token, 'correo': final String correo} => (
          token: token,
          correo: correo,
        ),
        _ => null,
      };

  Object? _registrar(String metodo, String ruta, Object? cuerpo) {
    enviados.add((metodo: metodo, ruta: ruta, cuerpo: cuerpo));
    return _respuestaDe(ruta, cuerpo);
  }

  Object? _respuestaDe(String ruta, [Object? cuerpo]) {
    if (!_respuestas.containsKey(ruta)) {
      throw ErrorDeApi(404, 'No hay respuesta de ejemplo para $ruta');
    }
    final guardada = _respuestas[ruta];
    final respuesta = guardada is RespuestaSegunCuerpo
        ? guardada(cuerpo)
        : guardada;
    if (respuesta is ErrorDeApi) throw respuesta;
    return respuesta;
  }
}
