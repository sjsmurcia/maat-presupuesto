import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';

typedef _Json = Map<String, Object?>;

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

  /// La vista con las líneas, los subtotales y el año anterior, ya
  /// filtrados por las áreas del usuario (D52 y D67).
  Future<VistaDelPresupuesto> verPresupuesto({
    required String empresaId,
    required int anio,
  }) async {
    final respuesta = await _cliente.obtener(
      '/empresas/$empresaId/ejercicios/$anio/presupuesto',
    );
    return VistaDelPresupuesto.desdeJson(respuesta! as Map<String, Object?>);
  }

  /// El nombre de cada área por su id: la vista dice el responsable de una
  /// línea solo por su id. Leer el catálogo solo pide acceso (D52).
  Future<Map<String, String>> nombresDeAreas(String empresaId) async {
    final respuesta = await _cliente.obtener('/empresas/$empresaId/areas');
    return {
      for (final area in (respuesta! as List<Object?>).cast<_Json>())
        area['id']! as String: area['nombre']! as String,
    };
  }
}
