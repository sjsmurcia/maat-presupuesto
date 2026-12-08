import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';

typedef _Json = Map<String, Object?>;

final cicloApiProvider = Provider<CicloApi>(
  (ref) => CicloApi(ref.watch(clienteHttpProvider)),
);

/// El ciclo del año: crear el ejercicio y aprobar su presupuesto (D55 y
/// D31). Un error sube como `ErrorDeApi`, sin tocarlo, para que la pantalla
/// muestre su mensaje tal cual.
class CicloApi {
  const CicloApi(this._cliente);

  final ClienteHttp _cliente;

  Future<void> crearEjercicio({
    required String empresaId,
    required int anio,
  }) => _cliente.enviar(
    '/empresas/$empresaId/ejercicios',
    cuerpo: {'anio': anio},
  );

  /// La empresa con el ejercicio actual que trae `GET /empresas` (D61): el
  /// año, el mes abierto y el estado los dice la API, no el navegador.
  Future<EmpresaElegida> ponerAlDia(EmpresaElegida empresa) async {
    final filas = (await _cliente.obtener('/empresas'))! as List<Object?>;
    final fila = filas.cast<_Json>().firstWhere((f) => f['id'] == empresa.id);
    return empresa.conEjercicio(
      ejercicioActual: fila['ejercicio_actual'] as int?,
      mesAbierto: fila['mes_abierto'] as int?,
      estadoPresupuesto: fila['estado_presupuesto'] as String?,
    );
  }

  /// Rechaza un ejercicio sin líneas o sin sus períodos (D60).
  Future<void> aprobar({required String empresaId, required int anio}) =>
      _cliente.enviar('/empresas/$empresaId/ejercicios/$anio/aprobar');
}
