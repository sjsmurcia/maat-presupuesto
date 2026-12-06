import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ajustes_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';

/// En qué va la revisión de un ajuste: aprobarlo, rechazarlo o anularlo.
sealed class EstadoDeLaRevision {
  const EstadoDeLaRevision();
}

final class SinRevisar extends EstadoDeLaRevision {
  const SinRevisar();
}

/// Ya va en camino: otro toque no manda otra revisión.
final class RevisionEnCamino extends EstadoDeLaRevision {
  const RevisionEnCamino();
}

/// La API no la aceptó, y su mensaje se muestra tal cual: por ejemplo, los
/// cuatro ojos (D116).
final class RevisionRechazada extends EstadoDeLaRevision {
  const RevisionRechazada(this.mensaje);

  final String mensaje;
}

final NotifierProvider<RevisarAjuste, EstadoDeLaRevision>
revisarAjusteProvider = NotifierProvider.autoDispose(RevisarAjuste.new);

/// Revisa un ajuste y, si la API lo acepta, vuelve a pedir la lista y la
/// vista: un ajuste aprobado cambia el vigente (D118).
class RevisarAjuste extends Notifier<EstadoDeLaRevision> {
  @override
  EstadoDeLaRevision build() => const SinRevisar();

  Future<void> aprobar(EjercicioDeLosAjustes ejercicio, String ajusteId) =>
      _revisar(ejercicio, (api) => api.aprobar(ejercicio, ajusteId));

  Future<void> rechazar(
    EjercicioDeLosAjustes ejercicio,
    String ajusteId, {
    required String motivo,
  }) => _revisar(
    ejercicio,
    (api) => api.rechazar(ejercicio, ajusteId, motivo: motivo),
  );

  /// Registra el ajuste al revés, que queda pendiente de aprobar (D115).
  Future<void> anular(
    EjercicioDeLosAjustes ejercicio,
    String ajusteId, {
    required String motivo,
  }) => _revisar(
    ejercicio,
    (api) => api.anular(ejercicio, ajusteId, motivo: motivo),
  );

  /// Un fallo sin mensaje de la API, como un corte de red, deja volver a
  /// intentar y sigue su camino: no se disfraza de rechazo.
  Future<void> _revisar(
    EjercicioDeLosAjustes ejercicio,
    Future<void> Function(AjustesApi api) envio,
  ) async {
    if (state is RevisionEnCamino) return;
    state = const RevisionEnCamino();
    try {
      await envio(ref.read(ajustesApiProvider));
      if (!ref.mounted) return;
      state = const SinRevisar();
      ref
        ..invalidate(ajustesProvider(ejercicio))
        ..invalidate(presupuestoProvider(ejercicio));
    } on ErrorDeApi catch (error) {
      if (ref.mounted) state = RevisionRechazada(error.mensaje);
    } on Object {
      if (ref.mounted) state = const SinRevisar();
      rethrow;
    }
  }
}
