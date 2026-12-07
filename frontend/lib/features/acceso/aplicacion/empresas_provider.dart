import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/features/acceso/datos/acceso_api.dart';
import 'package:maat_presupuesto/features/acceso/datos/empresa_con_acceso.dart';

/// Se descarta al salir de la pantalla: volver a cambiar de empresa trae la
/// lista de nuevo.
final AsyncNotifierProvider<EmpresasNotifier, List<EmpresaConAcceso>>
empresasProvider = AsyncNotifierProvider.autoDispose(
  EmpresasNotifier.new,
  retry: _sinReintentos,
);

/// Un error de la API no se arregla solo: se muestra su mensaje y el
/// usuario decide si reintentar.
Duration? _sinReintentos(int intentos, Object error) => null;

/// Las empresas del usuario.
class EmpresasNotifier extends AsyncNotifier<List<EmpresaConAcceso>> {
  @override
  Future<List<EmpresaConAcceso>> build() =>
      ref.watch(accesoApiProvider).listarEmpresas();
}
