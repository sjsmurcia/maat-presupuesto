import 'dart:async';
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

/// Responde por ruta, en el orden de la lista, y guarda cada petición. El
/// refresco puede esperar, para que dos llamadas fallen antes de renovar.
class _AdaptadorPorRuta implements HttpClientAdapter {
  _AdaptadorPorRuta(this._respuestas);

  final Map<String, List<(int, Object)>> _respuestas;
  final List<RequestOptions> pedidos = [];
  Completer<void>? esperaDelRefresco;

  int vecesA(String ruta) => pedidos.where((p) => p.path == ruta).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    pedidos.add(options);
    if (options.path == '/auth/refresh') await esperaDelRefresco?.future;
    final (codigo, cuerpo) = _respuestas[options.path]!.removeAt(0);
    return ResponseBody.fromString(
      jsonEncode(cuerpo),
      codigo,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// El token en memoria, como lo guarda la sesión.
class _TokenEnMemoria {
  String? valor = 'tk-viejo';
}

({ClienteHttpDio cliente, _AdaptadorPorRuta adaptador, _TokenEnMemoria token})
_clienteQueRenueva(Map<String, List<(int, Object)>> respuestas) {
  final adaptador = _AdaptadorPorRuta(respuestas);
  final token = _TokenEnMemoria();
  final dio = Dio(BaseOptions(baseUrl: 'https://ejemplo.test/api'))
    ..httpClientAdapter = adaptador;
  final cliente = ClienteHttpDio.conDio(
    dio,
    token: () => token.valor,
    guardarToken: (nuevo) => token.valor = nuevo,
  );
  return (cliente: cliente, adaptador: adaptador, token: token);
}

const (int, Object) _vencido = (401, {'mensaje': 'La sesión venció.'});
const (int, Object) _refrescoBueno = (
  200,
  {'access_token': 'tk-nuevo', 'token_type': 'bearer', 'expires_in': 900},
);

Matcher _errorDeApi(int codigo, String mensaje) => throwsA(
  isA<ErrorDeApi>()
      .having((e) => e.codigo, 'codigo', codigo)
      .having((e) => e.mensaje, 'mensaje', mensaje),
);

void main() {
  test(
    'un 401 en una ruta de negocio renueva, guarda el token nuevo y reintenta '
    'con él',
    () async {
      // Arrange
      final (:cliente, :adaptador, :token) = _clienteQueRenueva({
        '/empresas': [
          _vencido,
          (200, ['ok']),
        ],
        '/auth/refresh': [_refrescoBueno],
      });

      // Act
      final respuesta = await cliente.obtener('/empresas');

      // Assert
      expect(respuesta, ['ok']);
      expect(token.valor, 'tk-nuevo');
      expect(adaptador.vecesA('/auth/refresh'), 1);
      final reintento = adaptador.pedidos.last;
      expect(reintento.headers['Authorization'], 'Bearer tk-nuevo');
    },
  );

  test('dos llamadas que fallan a la vez comparten un solo refresco', () async {
    // Arrange
    final (:cliente, :adaptador, token: _) = _clienteQueRenueva({
      '/a': [
        _vencido,
        (200, {'ruta': 'a'}),
      ],
      '/b': [
        _vencido,
        (200, {'ruta': 'b'}),
      ],
      '/auth/refresh': [_refrescoBueno],
    });
    adaptador.esperaDelRefresco = Completer<void>();

    // Act: las dos reciben su 401 antes de que el refresco conteste.
    final a = cliente.obtener('/a');
    final b = cliente.obtener('/b');
    await Future<void>.delayed(Duration.zero);
    adaptador.esperaDelRefresco!.complete();

    // Assert
    expect(await a, {'ruta': 'a'});
    expect(await b, {'ruta': 'b'});
    expect(adaptador.vecesA('/auth/refresh'), 1);
  });

  test('un 401 en una ruta de /auth/ no renueva', () async {
    // Arrange
    final (:cliente, :adaptador, token: _) = _clienteQueRenueva({
      '/auth/login': [
        (401, {'mensaje': 'El correo o la contraseña no coinciden.'}),
      ],
    });

    // Act y Assert
    await expectLater(
      cliente.enviar('/auth/login'),
      _errorDeApi(401, 'El correo o la contraseña no coinciden.'),
    );
    expect(adaptador.vecesA('/auth/refresh'), 0);
  });

  test(
    'si el refresco da 401, la sesión se limpia y sube el 401 original',
    () async {
      // Arrange
      final (:cliente, adaptador: _, :token) = _clienteQueRenueva({
        '/empresas': [_vencido],
        '/auth/refresh': [
          (401, {'mensaje': 'La sesión terminó.'}),
        ],
      });

      // Act y Assert
      await expectLater(
        cliente.obtener('/empresas'),
        _errorDeApi(401, 'La sesión venció.'),
      );
      expect(token.valor, isNull);
    },
  );

  test(
    'si el refresco falla con un 500, la sesión no se toca y sube el 401 '
    'original',
    () async {
      // Arrange
      final (:cliente, adaptador: _, :token) = _clienteQueRenueva({
        '/empresas': [_vencido],
        '/auth/refresh': [
          (500, {'mensaje': 'Falló el servidor.'}),
        ],
      });

      // Act y Assert
      await expectLater(
        cliente.obtener('/empresas'),
        _errorDeApi(401, 'La sesión venció.'),
      );
      expect(token.valor, 'tk-viejo');
    },
  );

  test(
    'si el reintento vuelve a dar 401, no hay un segundo refresco',
    () async {
      // Arrange
      final (:cliente, :adaptador, token: _) = _clienteQueRenueva({
        '/empresas': [_vencido, _vencido],
        '/auth/refresh': [_refrescoBueno, _refrescoBueno],
      });

      // Act y Assert
      await expectLater(
        cliente.obtener('/empresas'),
        _errorDeApi(401, 'La sesión venció.'),
      );
      expect(adaptador.vecesA('/auth/refresh'), 1);
    },
  );

  test(
    'subir un archivo con el token vencido renueva y reintenta con el mismo '
    'archivo',
    () async {
      // Arrange
      final (:cliente, :adaptador, token: _) = _clienteQueRenueva({
        '/real/archivo': [
          _vencido,
          (200, {'carga_id': 'c1'}),
        ],
        '/auth/refresh': [_refrescoBueno],
      });

      // Act
      final respuesta = await cliente.subirArchivo(
        '/real/archivo',
        nombre: 'real.xlsx',
        bytes: utf8.encode('cuenta,monto'),
      );

      // Assert
      final reintento = adaptador.pedidos.last;
      expect(respuesta, {'carga_id': 'c1'});
      expect(reintento.headers['Authorization'], 'Bearer tk-nuevo');
      expect(
        (reintento.data as FormData).files.single.value.filename,
        'real.xlsx',
      );
    },
  );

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
