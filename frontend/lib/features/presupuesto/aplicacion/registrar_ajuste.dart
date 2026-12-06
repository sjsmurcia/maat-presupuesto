import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ajustes_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';

/// Lo que se lleva escrito en el diálogo del ajuste: el monto, como texto.
typedef FormularioDeAjuste = ({
  String tipo,
  String? desdeLinea,
  int? desdeMes,
  String? haciaLinea,
  int? haciaMes,
  String monto,
  String motivo,
});

/// Qué lado del diálogo usa cada tipo: el traslado sale de una línea y
/// llega a otra; el aumento solo llega y la rebaja solo sale (D32).
const Map<String, ({bool sale, bool llega})> ladosDelTipo = {
  'TRASLADO': (sale: true, llega: true),
  'AUMENTO': (sale: false, llega: true),
  'REBAJA': (sale: true, llega: false),
};

/// Los movimientos del formulario, con el signo de la API (lo que sale
/// baja y lo que llega sube), o null si le falta algo para enviarse. Si
/// cuadran con las reglas del ajuste lo dice la API.
List<MovimientoNuevo>? movimientosDelFormulario(FormularioDeAjuste f) {
  final lados = ladosDelTipo[f.tipo]!;
  final monto = Decimal.tryParse(f.monto.replaceAll(',', ''));
  if (monto == null || f.motivo.trim().isEmpty) return null;
  final sale = _movimiento(f.desdeLinea, f.desdeMes, -monto);
  final llega = _movimiento(f.haciaLinea, f.haciaMes, monto);
  if ((lados.sale && sale == null) || (lados.llega && llega == null)) {
    return null;
  }
  return [?(lados.sale ? sale : null), ?(lados.llega ? llega : null)];
}

MovimientoNuevo? _movimiento(String? linea, int? mes, Decimal monto) =>
    switch ((linea, mes)) {
      (final String linea, final int mes) => (
        lineaId: linea,
        mes: mes,
        monto: monto,
      ),
      _ => null,
    };

/// En qué va el registro del ajuste del diálogo.
sealed class RegistroDelAjuste {
  const RegistroDelAjuste();
}

final class SinRegistrar extends RegistroDelAjuste {
  const SinRegistrar();
}

/// Ya va en camino: otro toque no lo manda de nuevo.
final class AjusteEnCamino extends RegistroDelAjuste {
  const AjusteEnCamino();
}

/// Quedó pendiente, hasta que otro usuario lo apruebe (D116).
final class AjusteRegistrado extends RegistroDelAjuste {
  const AjusteRegistrado();
}

/// La API no lo aceptó, y su mensaje se muestra tal cual.
final class AjusteRechazado extends RegistroDelAjuste {
  const AjusteRechazado(this.mensaje);

  final String mensaje;
}

final NotifierProvider<RegistrarAjuste, RegistroDelAjuste>
registrarAjusteProvider = NotifierProvider.autoDispose(RegistrarAjuste.new);

class RegistrarAjuste extends Notifier<RegistroDelAjuste> {
  @override
  RegistroDelAjuste build() => const SinRegistrar();

  /// Si la API lo acepta, vuelve a pedir la lista de los ajustes. Un fallo
  /// sin mensaje de la API, como un corte de red, deja volver a intentar y
  /// sigue su camino: no se disfraza de rechazo.
  Future<void> registrar(
    EjercicioDeLosAjustes ejercicio,
    FormularioDeAjuste formulario,
  ) async {
    final movimientos = movimientosDelFormulario(formulario);
    if (movimientos == null || state is AjusteEnCamino) return;
    state = const AjusteEnCamino();
    try {
      await ref
          .read(ajustesApiProvider)
          .registrar(
            ejercicio,
            tipo: formulario.tipo,
            motivo: formulario.motivo.trim(),
            movimientos: movimientos,
          );
      if (!ref.mounted) return;
      state = const AjusteRegistrado();
      ref.invalidate(ajustesProvider(ejercicio));
    } on ErrorDeApi catch (error) {
      if (ref.mounted) state = AjusteRechazado(error.mensaje);
    } on Object {
      if (ref.mounted) state = const SinRegistrar();
      rethrow;
    }
  }
}
