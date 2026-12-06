import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';

/// Lo que respondió la API al cerrar un mes.
sealed class ResultadoDelCierre {
  const ResultadoDelCierre(this.mes);

  final int mes;
}

final class MesCerrado extends ResultadoDelCierre {
  const MesCerrado(super.mes);
}

/// Un 409 con su motivo, que la pantalla muestra tal cual.
final class CierreRechazado extends ResultadoDelCierre {
  const CierreRechazado(super.mes, this.mensaje);

  final String mensaje;
}

final NotifierProvider<CerrarMes, ResultadoDelCierre?> cerrarMesProvider =
    NotifierProvider.autoDispose(CerrarMes.new);

/// Cierra el mes abierto; null mientras no se intenta.
class CerrarMes extends Notifier<ResultadoDelCierre?> {
  @override
  ResultadoDelCierre? build() => null;

  /// Después de cerrar vuelve a pedir la foto, que la API ya da cerrada.
  Future<void> cerrar(MesDelCierre mes) async {
    try {
      await ref.read(cierreApiProvider).cerrar(mes.empresa, mes.anio, mes.mes);
      state = MesCerrado(mes.mes);
      ref.invalidate(vistaDelMesProvider(mes));
    } on ErrorDeApi catch (error) {
      state = CierreRechazado(mes.mes, error.mensaje);
    }
  }
}
