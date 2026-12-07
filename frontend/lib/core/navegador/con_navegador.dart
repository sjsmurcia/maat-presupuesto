import 'dart:js_interop';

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
