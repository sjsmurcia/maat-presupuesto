import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/datos/reglas_api.dart';
import 'package:maat_presupuesto/features/reglas/datos/version_nueva.dart';

/// Se descarta al cerrar el editor, para que un error viejo no aparezca al
/// abrirlo otra vez.
final NotifierProvider<GuardarVersionNotifier, String?> guardarVersionProvider =
    NotifierProvider.autoDispose(GuardarVersionNotifier.new);

/// Guarda una versión nueva. Su estado es el mensaje de la API cuando no se
/// guardó, que el editor muestra tal cual; null si no hay error.
class GuardarVersionNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  /// Devuelve si se guardó. Al guardar, las reglas se vuelven a pedir: la
  /// anterior del mismo mes quedó reemplazada (D79).
  Future<bool> guardar(
    EjercicioDeLaEmpresa ejercicio,
    VersionNueva version,
  ) async {
    final (:empresaId, :anio) = ejercicio;
    try {
      await ref.read(reglasApiProvider).crearVersion(empresaId, anio, version);
    } on ErrorDeApi catch (error) {
      state = error.mensaje;
      return false;
    }
    state = null;
    ref.invalidate(reglasDelEjercicioProvider(ejercicio));
    return true;
  }
}
