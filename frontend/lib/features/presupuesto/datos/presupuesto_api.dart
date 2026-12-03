import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';

final presupuestoApiProvider = Provider<PresupuestoApi>(
  (ref) => PresupuestoApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API del presupuesto. Un error sube como `ErrorDeApi`, sin
/// tocarlo, para que la pantalla muestre su mensaje tal cual.
class PresupuestoApi {
  const PresupuestoApi(this._cliente);

  final ClienteHttp _cliente;

  /// Las líneas del ejercicio que el usuario puede ver: un responsable de
  /// área recibe solo las de sus áreas, y eso lo filtra la API (D52).
  Future<List<LineaDeDetalle>> listarLineas({
    required String empresaId,
    required int anio,
  }) async {
    final respuesta = await _cliente.obtener(
      '/empresas/$empresaId/ejercicios/$anio/lineas',
    );
    return (respuesta! as List<Object?>)
        .map((json) => LineaDeDetalle.desdeJson(json! as Map<String, Object?>))
        .toList();
  }
}
