import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';

final reportesApiProvider = Provider<ReportesApi>(
  (ref) => ReportesApi(ref.watch(clienteHttpProvider)),
);

/// El reporte que se pide. Sin área, la API trae la primera que el usuario
/// ve con algo.
typedef ConsultaDelReporte = ({
  String empresa,
  int anio,
  int mes,
  String? areaId,
});

/// El área va en la ruta y no aparte: así cada área es otra respuesta,
/// también en el cliente falso.
String rutaDeLaEjecucion(ConsultaDelReporte consulta) {
  final ruta =
      '/empresas/${consulta.empresa}/ejercicios/${consulta.anio}'
      '/meses/${consulta.mes}/reportes/ejecucion-por-area';
  final areaId = consulta.areaId;
  return areaId == null ? ruta : '$ruta?area_id=$areaId';
}

/// Lee los reportes. Un rechazo, como el 409 del presupuesto sin aprobar
/// (D108), sube como `ErrorDeApi` con el mensaje que la pantalla muestra.
class ReportesApi {
  const ReportesApi(this._cliente);

  final ClienteHttp _cliente;

  Future<EjecucionPorArea> obtenerLaEjecucion(
    ConsultaDelReporte consulta,
  ) async {
    final respuesta = await _cliente.obtener(rutaDeLaEjecucion(consulta));
    return EjecucionPorArea.desdeJson(respuesta! as Map<String, Object?>);
  }
}
