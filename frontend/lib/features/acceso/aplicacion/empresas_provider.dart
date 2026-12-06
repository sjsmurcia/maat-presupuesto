import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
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

/// Las empresas del usuario, y la salida de la sesión.
class EmpresasNotifier extends AsyncNotifier<List<EmpresaConAcceso>> {
  @override
  Future<List<EmpresaConAcceso>> build() =>
      ref.watch(accesoApiProvider).listarEmpresas();

  /// Lo local se limpia aunque la API falle (D54): un refresco que no se
  /// revocó vence solo.
  Future<void> cerrarSesion() async {
    try {
      await ref.read(accesoApiProvider).cerrarSesion();
    } on Exception {
      // Se sale igual.
    }
    ref.read(sesionProvider.notifier).cerrar();
  }
}
