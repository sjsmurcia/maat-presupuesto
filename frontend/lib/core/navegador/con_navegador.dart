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
