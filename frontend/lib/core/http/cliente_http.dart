import 'dart:convert';
import 'dart:typed_data';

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

  /// GET de un archivo, como la plantilla de una importación: sus bytes.
  Future<Uint8List> descargar(String ruta);

  /// Pide un token nuevo con la cookie del refresco (D54). Devuelve null si
  /// no hay sesión que renovar o si no se pudo.
  Future<SesionRenovada?> renovarSesion();
}

/// El token nuevo del refresco y de quién es: con el correo, la app rehace la
/// sesión al recargar (D129).
typedef SesionRenovada = ({String token, String correo});

/// Corre la tarea cuando le toca: las pestañas se turnan para renovar, porque
/// dos refrescos con la misma cookie parecen un robo (D51 y D129).
typedef EnTurno = Future<T> Function<T>(Future<T> Function() tarea);

Future<T> _sinTurno<T>(Future<T> Function() tarea) => tarea();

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
    EnTurno enTurno = _sinTurno,
  }) : this.conDio(
         Dio(BaseOptions(baseUrl: urlBase)),
         token: token,
         guardarToken: guardarToken,
         enTurno: enTurno,
       );

  /// Recibe el `Dio` ya armado: los tests le ponen un adaptador sin red.
  ClienteHttpDio.conDio(
    this._dio, {
    LeerToken? token,
    GuardarToken? guardarToken,
    this._enTurno = _sinTurno,
  }) : _guardarToken = guardarToken {
    if (token != null) _dio.interceptors.add(_ConToken(token));
    if (guardarToken != null) {
      _dio.interceptors.add(_ConRenovacion(_dio, renovarSesion));
    }
  }

  final Dio _dio;
  final GuardarToken? _guardarToken;
  final EnTurno _enTurno;
  Future<SesionRenovada?>? _renovacion;

  /// Las llamadas que renuevan a la vez comparten la misma renovación.
  @override
  Future<SesionRenovada?> renovarSesion() => _renovacion ??= _enTurno(
    _renovar,
  ).whenComplete(() => _renovacion = null);

  /// Solo un 401 del refresco termina la sesión: si falla la red o el
  /// servidor, la sesión se queda.
  Future<SesionRenovada?> _renovar() async {
    try {
      final respuesta = await _dio.post<Map<String, Object?>>('/auth/refresh');
      final datos = respuesta.data!;
      final token = datos['access_token']! as String;
      _guardarToken?.call(token);
      return (token: token, correo: datos['correo']! as String);
    } on DioException catch (fallo) {
      if (fallo.response?.statusCode == 401) _guardarToken?.call(null);
      return null;
    }
  }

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

  @override
  Future<Uint8List> descargar(String ruta) async {
    final bytes = await _pedir(
      () => _dio.get<Object?>(
        ruta,
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    return Uint8List.fromList(bytes! as List<int>);
  }

  /// Un error que trae `{mensaje}` sale como `ErrorDeApi`, para que la
  /// pantalla lo muestre tal cual. Uno sin mensaje no se disfraza.
  Future<Object?> _pedir(Future<Response<Object?>> Function() pedido) async {
    try {
      return (await pedido()).data;
    } on DioException catch (error) {
      final respuesta = error.response;
      if ((respuesta?.statusCode, _mensajeDe(respuesta?.data)) case (
        final int codigo,
        final String mensaje,
      )) {
        throw ErrorDeApi(codigo, mensaje);
      }
      rethrow;
    }
  }
}

/// El `{mensaje}` de un error. Al descargar un archivo, el error llega en
/// bytes: se lee como el JSON que es.
String? _mensajeDe(Object? datos) =>
    switch (datos is List<int> ? _jsonDe(datos) : datos) {
      {'mensaje': final String mensaje} => mensaje,
      _ => null,
    };

Object? _jsonDe(List<int> bytes) {
  try {
    return jsonDecode(utf8.decode(bytes));
  } on FormatException {
    return null;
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

/// Ante un 401 de una ruta de negocio, renueva una sola vez y reintenta. Si
/// la renovación no se pudo, sube el error original.
class _ConRenovacion extends Interceptor {
  _ConRenovacion(this._dio, this._renovarSesion);

  static const _yaReintentada = 'ya_reintentada';

  final Dio _dio;
  final Future<SesionRenovada?> Function() _renovarSesion;

  @override
  Future<void> onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    if (!_debeRenovar(error)) return handler.next(error);
    if (await _renovarSesion() == null) return handler.next(error);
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
}
