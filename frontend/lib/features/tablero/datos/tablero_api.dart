import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';

final tableroApiProvider = Provider<TableroApi>(
  (ref) => TableroApi(ref.watch(clienteHttpProvider)),
);

/// El tablero que se pide: de qué empresa, de qué ejercicio y de qué mes.
typedef ConsultaDelTablero = ({String empresa, int anio, int mes});

String rutaDelTablero(ConsultaDelTablero consulta) =>
    '/empresas/${consulta.empresa}/ejercicios/${consulta.anio}'
    '/meses/${consulta.mes}/tablero';

/// Lee el tablero. Un rechazo, como el 409 del presupuesto sin aprobar
/// (D108), sube como `ErrorDeApi` con el mensaje que la pantalla muestra.
class TableroApi {
  const TableroApi(this._cliente);

  final ClienteHttp _cliente;

  Future<Tablero> obtener(ConsultaDelTablero consulta) async {
    final respuesta = await _cliente.obtener(rutaDelTablero(consulta));
    return Tablero.desdeJson(respuesta! as Map<String, Object?>);
  }
}
