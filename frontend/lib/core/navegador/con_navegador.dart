import 'dart:async';
import 'dart:js_interop';

import 'package:maat_presupuesto/core/navegador/memoria_de_la_pestana.dart';

/// Las pestañas del sitio comparten la cookie del refresco: renuevan de a una,
/// con el candado del navegador (Web Locks). Fuera de HTTPS no hay candados,
/// y la tarea corre sin esperar.
Future<T> enTurnoEntrePestanas<T>(Future<T> Function() tarea) async {
  final candados = _candados;
  if (candados == null) return tarea();
  late T resultado;
  // El navegador presta el candado mientras la promesa de la tarea no se
  // cumple.
  JSPromise<JSAny?> conElCandado(JSAny? _) =>
      tarea().then((valor) => resultado = valor).toJS;
  await candados.request(_turnoDelRefresco, conElCandado.toJS).toDart;
  return resultado;
}

const _turnoDelRefresco = 'mp_refresco';

@JS('navigator.locks')
external _Candados? get _candados;

extension type _Candados._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(String nombre, JSFunction tarea);
}

/// El `sessionStorage`: aguanta la recarga, cada pestaña tiene el suyo y se
/// borra al cerrarla (D129).
MemoriaDeLaPestana crearMemoriaDeLaPestana() => const _SessionStorage();

const _claveDeLaEmpresa = 'mp_empresa';

class _SessionStorage implements MemoriaDeLaPestana {
  const _SessionStorage();

  @override
  String? leerEmpresa() => _sessionStorage.getItem(_claveDeLaEmpresa);

  @override
  void guardarEmpresa(String? id) => id == null
      ? _sessionStorage.removeItem(_claveDeLaEmpresa)
      : _sessionStorage.setItem(_claveDeLaEmpresa, id);
}

@JS('sessionStorage')
external _Almacen get _sessionStorage;

extension type _Almacen._(JSObject _) implements JSObject {
  external String? getItem(String clave);
  external void setItem(String clave, String valor);
  external void removeItem(String clave);
}

/// Lo que dice el navegador de la red al escucharlo, y después cada cambio
/// (D134). Al dejar de escuchar, se quitan los oyentes de la ventana.
Stream<bool> cambiosDeLaRed() {
  late final StreamController<bool> cambios;
  final conRed = ((JSAny? _) => cambios.add(true)).toJS;
  final sinRed = ((JSAny? _) => cambios.add(false)).toJS;
  cambios = StreamController<bool>(
    onListen: () {
      cambios.add(_navegador.onLine);
      _ventana
        ..addEventListener('online', conRed)
        ..addEventListener('offline', sinRed);
    },
    onCancel: () {
      _ventana
        ..removeEventListener('online', conRed)
        ..removeEventListener('offline', sinRed);
    },
  );
  return cambios.stream;
}

@JS('navigator')
external _Navegador get _navegador;

extension type _Navegador._(JSObject _) implements JSObject {
  external bool get onLine;
}

@JS('window')
external _Ventana get _ventana;

extension type _Ventana._(JSObject _) implements JSObject {
  external void addEventListener(String evento, JSFunction oyente);
  external void removeEventListener(String evento, JSFunction oyente);
}
