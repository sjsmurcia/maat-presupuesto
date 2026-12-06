import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';

/// En qué va el cierre de un mes: en camino o lo que respondió la API.
sealed class PasoDelCierre {
  const PasoDelCierre(this.mes);

  final int mes;
}

/// La API todavía no responde: no se manda otro cierre.
final class CierreEnCamino extends PasoDelCierre {
  const CierreEnCamino(super.mes);
}

final class MesCerrado extends PasoDelCierre {
  const MesCerrado(super.mes);
}

/// Un 409 con su motivo, que la pantalla muestra tal cual.
final class CierreRechazado extends PasoDelCierre {
  const CierreRechazado(super.mes, this.mensaje);

  final String mensaje;
}

final NotifierProvider<CerrarMes, PasoDelCierre?> cerrarMesProvider =
    NotifierProvider.autoDispose(CerrarMes.new);

/// Cierra el mes abierto; null mientras no se intenta.
class CerrarMes extends Notifier<PasoDelCierre?> {
  @override
  PasoDelCierre? build() => null;

  /// Mientras el cierre va en camino, otro `cerrar` no lo manda de nuevo.
  /// Después de cerrar vuelve a pedir la foto, que la API ya da cerrada.
  Future<void> cerrar(MesDelCierre mes) async {
    if (state is CierreEnCamino) return;
    state = CierreEnCamino(mes.mes);
    final siguiente = await _cerrar(mes);
    if (!ref.mounted) return;
    state = siguiente;
    if (siguiente is MesCerrado) ref.invalidate(vistaDelMesProvider(mes));
  }

  /// Un fallo sin mensaje de la API, como un corte de red, vuelve a dejar
  /// cerrar y sigue su camino: no se disfraza de rechazo.
  Future<PasoDelCierre> _cerrar(MesDelCierre mes) async {
    try {
      await ref.read(cierreApiProvider).cerrar(mes.empresa, mes.anio, mes.mes);
      return MesCerrado(mes.mes);
    } on ErrorDeApi catch (error) {
      return CierreRechazado(mes.mes, error.mensaje);
    } on Object {
      if (ref.mounted) state = null;
      rethrow;
    }
  }
}
