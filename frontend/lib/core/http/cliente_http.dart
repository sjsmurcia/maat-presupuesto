import 'package:dio/dio.dart';

/// El puerto por el que las pantallas hablan con la API. Las pantallas no
/// saben si del otro lado está la API de verdad o el adaptador falso.
abstract interface class ClienteHttp {
  Future<Object?> obtener(String ruta, {Map<String, String> parametros});

  Future<Object?> enviar(String ruta, {Object? cuerpo});

  /// PATCH: cambia solo los campos que van en el cuerpo.
  Future<Object?> actualizar(String ruta, {Object? cuerpo});

  /// PUT: reemplaza el recurso completo con el cuerpo.
  Future<Object?> reemplazar(String ruta, {Object? cuerpo});

  /// DELETE: borra el recurso de la ruta.
  Future<Object?> borrar(String ruta);

  /// POST multipart: el archivo va en el campo `archivo`, que es el nombre
  /// que la API espera, junto con los `campos` de formulario que pida.
  Future<Object?> subirArchivo(
    String ruta, {
    required String nombre,
    required List<int> bytes,
    Map<String, String> campos,
  });
}

/// Un error de la API, con el mensaje que la pantalla muestra tal cual: las
/// reglas y sus mensajes viven en el dominio, no en la pantalla.
class ErrorDeApi implements Exception {
  const ErrorDeApi(this.codigo, this.mensaje, {this.campo});

  final int codigo;
  final String mensaje;

  /// El dato que falló, para mostrar el error en su lugar. Es null cuando el
  /// error es de toda la acción, como un 401.
  final String? campo;

  @override
  String toString() => 'ErrorDeApi($codigo): $mensaje';
}

/// Lee el token de acceso de la sesión en el momento de cada llamada: el
/// token cambia al entrar y al salir, y el cliente se arma una sola vez.
typedef LeerToken = String? Function();

/// Guarda el token que trae el refresco, o null cuando la sesión terminó.
typedef GuardarToken = void Function(String? token);

/// El adaptador de la API de verdad. Manda el token como Bearer y, ante un
/// 401, lo renueva con el refresco de la cookie (D54).
class ClienteHttpDio implements ClienteHttp {
  ClienteHttpDio(
    String urlBase, {
    LeerToken? token,
    GuardarToken? guardarToken,
  }) : this.conDio(
         Dio(BaseOptions(baseUrl: urlBase)),
         token: token,
         guardarToken: guardarToken,
       );

  /// Recibe el `Dio` ya armado: los tests le ponen un adaptador sin red.
  ClienteHttpDio.conDio(
    this._dio, {
    LeerToken? token,
    GuardarToken? guardarToken,
  }) {
    if (token != null) _dio.interceptors.add(_ConToken(token));
    if (guardarToken != null) {
      _dio.interceptors.add(_ConRenovacion(_dio, guardarToken));
    }
  }

  final Dio _dio;

  @override
  Future<Object?> obtener(
    String ruta, {
    Map<String, String> parametros = const {},
  }) => _pedir(() => _dio.get<Object?>(ruta, queryParameters: parametros));

  @override
  Future<Object?> enviar(String ruta, {Object? cuerpo}) =>
      _pedir(() => _dio.post<Object?>(ruta, data: cuerpo));

  @override
  Future<Object?> actualizar(String ruta, {Object? cuerpo}) =>
      _pedir(() => _dio.patch<Object?>(ruta, data: cuerpo));

  @override
  Future<Object?> reemplazar(String ruta, {Object? cuerpo}) =>
      _pedir(() => _dio.put<Object?>(ruta, data: cuerpo));

  @override
  Future<Object?> borrar(String ruta) =>
      _pedir(() => _dio.delete<Object?>(ruta));

  @override
  Future<Object?> subirArchivo(
    String ruta, {
    required String nombre,
    required List<int> bytes,
    Map<String, String> campos = const {},
  }) {
    final formulario = FormData.fromMap({
      ...campos,
      'archivo': MultipartFile.fromBytes(bytes, filename: nombre),
    });
    return _pedir(() => _dio.post<Object?>(ruta, data: formulario));
  }

  /// Un error que trae `{mensaje}` sale como `ErrorDeApi`, para que la
  /// pantalla lo muestre tal cual. Uno sin mensaje no se disfraza.
  Future<Object?> _pedir(Future<Response<Object?>> Function() pedido) async {
    try {
      return (await pedido()).data;
    } on DioException catch (error) {
      if (error.response case Response(
        statusCode: final int codigo,
        data: {'mensaje': final String mensaje},
      )) {
        throw ErrorDeApi(codigo, mensaje);
      }
      rethrow;
    }
  }
}

/// Pone el `Authorization: Bearer` en cada llamada que sale con sesión; sin
/// token, como en el login, la llamada sale sin él.
class _ConToken extends Interceptor {
  _ConToken(this._token);

  final LeerToken _token;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _token();
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }
}

/// Ante un 401 de una ruta de negocio, renueva una sola vez y reintenta. Las
/// llamadas que fallan a la vez esperan la misma renovación.
class _ConRenovacion extends Interceptor {
  _ConRenovacion(this._dio, this._guardarToken);

  static const _yaReintentada = 'ya_reintentada';

  final Dio _dio;
  final GuardarToken _guardarToken;
  Future<String?>? _renovacion;

  @override
  Future<void> onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    if (!_debeRenovar(error)) return handler.next(error);
    final token = await (_renovacion ??= _renovar().whenComplete(
      () => _renovacion = null,
    ));
    if (token == null) return handler.next(error);
    final pedido = error.requestOptions..extra[_yaReintentada] = true;
    // Un formulario con archivo se envía una sola vez: el reintento va con una
    // copia.
    if (pedido.data case final FormData formulario) {
      pedido.data = formulario.clone();
    }
    try {
      handler.resolve(await _dio.fetch<Object?>(pedido));
    } on DioException catch (otroError) {
      handler.next(otroError);
    }
  }

  /// Las rutas `/auth/` nunca renuevan: su 401 es la respuesta.
  bool _debeRenovar(DioException error) =>
      error.response?.statusCode == 401 &&
      !error.requestOptions.path.startsWith('/auth/') &&
      error.requestOptions.extra[_yaReintentada] != true;

  /// Solo un 401 del refresco termina la sesión: si falla la red o el
  /// servidor, la sesión se queda y sube el error original.
  Future<String?> _renovar() async {
    try {
      final respuesta = await _dio.post<Map<String, Object?>>('/auth/refresh');
      final token = respuesta.data!['access_token']! as String;
      _guardarToken(token);
      return token;
    } on DioException catch (fallo) {
      if (fallo.response?.statusCode == 401) _guardarToken(null);
      return null;
    }
  }
}
