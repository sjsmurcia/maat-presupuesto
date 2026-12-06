import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';

/// Responde siempre lo mismo, sin red: la frontera que se reemplaza. Un
/// cuerpo en bytes sale tal cual, como un archivo; otro, como JSON.
class _AdaptadorFalso implements HttpClientAdapter {
  _AdaptadorFalso(this._codigo, this._cuerpo);

  final int _codigo;
  final Object _cuerpo;

  /// La última petición que salió, para revisar su método, encabezados y
  /// cuerpo.
  RequestOptions? pedido;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    pedido = options;
    final cuerpo = _cuerpo;
    if (cuerpo is Uint8List) return ResponseBody.fromBytes(cuerpo, _codigo);
    return ResponseBody.fromString(
      jsonEncode(cuerpo),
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

/// Un cliente que responde 200 y deja ver la petición que salió.
({ClienteHttpDio cliente, _AdaptadorFalso adaptador}) _clienteQueMira({
  LeerToken? token,
}) {
  final adaptador = _AdaptadorFalso(200, <String, Object?>{});
  final dio = Dio(BaseOptions(baseUrl: 'https://ejemplo.test/api'))
    ..httpClientAdapter = adaptador;
  return (
    cliente: ClienteHttpDio.conDio(dio, token: token),
    adaptador: adaptador,
  );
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

  test('descargar con un 200 devuelve los bytes del archivo', () async {
    // Arrange: los primeros bytes de un XLSX, que es un ZIP.
    final archivo = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04]);
    final cliente = _cliente(200, archivo);

    // Act
    final bytes = await cliente.descargar('/empresas/e1/cuentas/plantilla');

    // Assert
    expect(bytes, archivo);
  });

  test(
    'descargar con un 404 que trae mensaje lanza ErrorDeApi con ese mensaje',
    () {
      // Arrange: la respuesta llega en bytes, porque se pidió un archivo.
      final cliente = _cliente(404, {'mensaje': 'No existe el ejercicio'});

      // Act y Assert
      expect(
        () => cliente.descargar('/empresas/e1/ejercicios/2030/plantilla'),
        throwsA(
          isA<ErrorDeApi>()
              .having((e) => e.codigo, 'codigo', 404)
              .having((e) => e.mensaje, 'mensaje', 'No existe el ejercicio'),
        ),
      );
    },
  );

  test('con sesión, cada llamada lleva el token como Bearer', () async {
    // Arrange
    final (:cliente, :adaptador) = _clienteQueMira(token: () => 'tk-1');

    // Act
    await cliente.obtener('/empresas');

    // Assert
    expect(adaptador.pedido!.headers['Authorization'], 'Bearer tk-1');
  });

  test('sin token, la llamada sale sin Authorization', () async {
    // Arrange
    final (:cliente, :adaptador) = _clienteQueMira(token: () => null);

    // Act
    await cliente.enviar('/auth/login');

    // Assert
    expect(adaptador.pedido!.headers.containsKey('Authorization'), isFalse);
  });

  test('borrar manda un DELETE a la ruta', () async {
    // Arrange
    final (:cliente, :adaptador) = _clienteQueMira();

    // Act
    await cliente.borrar('/empresas/e1/ejercicios/2027/lineas/l1');

    // Assert
    expect(adaptador.pedido!.method, 'DELETE');
    expect(adaptador.pedido!.path, '/empresas/e1/ejercicios/2027/lineas/l1');
  });

  test(
    'subirArchivo manda el archivo en el campo archivo con sus campos',
    () async {
      // Arrange
      final (:cliente, :adaptador) = _clienteQueMira();

      // Act
      await cliente.subirArchivo(
        '/empresas/e1/ejercicios/2027/bases/b1/archivo',
        nombre: 'metros.csv',
        bytes: utf8.encode('destino,valor'),
        campos: {'mes_desde': '3'},
      );

      // Assert
      final formulario = adaptador.pedido!.data as FormData;
      expect(adaptador.pedido!.method, 'POST');
      expect(formulario.files.single.key, 'archivo');
      expect(formulario.files.single.value.filename, 'metros.csv');
      expect(Map.fromEntries(formulario.fields), {'mes_desde': '3'});
    },
  );
}
