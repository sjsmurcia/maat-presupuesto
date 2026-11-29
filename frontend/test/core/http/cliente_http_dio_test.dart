import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';

/// Responde siempre lo mismo, sin red: la frontera que se reemplaza.
class _AdaptadorFalso implements HttpClientAdapter {
  _AdaptadorFalso(this._codigo, this._cuerpo);

  final int _codigo;
  final Object _cuerpo;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(_cuerpo),
      _codigo,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ClienteHttpDio _cliente(int codigo, Object cuerpo) {
  final dio = Dio(BaseOptions(baseUrl: 'https://ejemplo.test/api'))
    ..httpClientAdapter = _AdaptadorFalso(codigo, cuerpo);
  return ClienteHttpDio.conDio(dio);
}

void main() {
  test('enviar con un 200 devuelve el cuerpo de la respuesta', () async {
    // Arrange
    final cliente = _cliente(200, {'access_token': 'tk-1'});

    // Act
    final respuesta = await cliente.enviar('/auth/login');

    // Assert
    expect(respuesta, {'access_token': 'tk-1'});
  });

  test(
    'enviar con un 401 que trae mensaje lanza ErrorDeApi con ese mensaje',
    () {
      final cliente = _cliente(401, {'mensaje': 'El correo no coincide.'});

      expect(
        () => cliente.enviar('/auth/login'),
        throwsA(
          isA<ErrorDeApi>()
              .having((e) => e.codigo, 'codigo', 401)
              .having((e) => e.mensaje, 'mensaje', 'El correo no coincide.'),
        ),
      );
    },
  );

  test('enviar con un error sin mensaje deja pasar la excepción de Dio', () {
    final cliente = _cliente(422, {'detail': <Object>[]});

    expect(
      () => cliente.enviar('/auth/login'),
      throwsA(isA<DioException>()),
    );
  });
}
