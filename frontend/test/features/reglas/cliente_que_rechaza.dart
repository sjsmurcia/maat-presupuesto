import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';

/// El falso responde lo mismo a GET y a POST en una ruta. Este anota lo que
/// se envía y lo rechaza con [error], para probar un rechazo de la API en
/// una ruta cuyo GET sí responde, como `…/reglas` o `/bases`.
class ClienteQueRechaza extends ClienteHttpFalso {
  ClienteQueRechaza(super._respuestas, this.error);

  final ErrorDeApi error;

  @override
  Future<Object?> enviar(String ruta, {Object? cuerpo}) async {
    await super.enviar(ruta, cuerpo: cuerpo);
    throw error;
  }
}
