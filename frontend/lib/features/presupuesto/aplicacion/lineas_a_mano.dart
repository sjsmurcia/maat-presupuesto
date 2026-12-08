import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:maat_presupuesto/features/presupuesto/datos/lineas_a_mano_api.dart';

/// Las opciones de la línea nueva de una empresa. Sin reintentos, como la
/// vista: un error de la API no se arregla solo.
final FutureProviderFamily<OpcionesDeLaLinea, String>
opcionesDeLaLineaProvider = FutureProvider.autoDispose
    .family<OpcionesDeLaLinea, String>(
      (ref, empresaId) => ref.watch(lineasAManoApiProvider).opciones(empresaId),
      retry: (_, _) => null,
    );

/// Lo que se lleva escrito en el diálogo de la línea nueva: los montos, como
/// texto. Un gasto compartido sin su genérico todavía no se envía.
typedef FormularioDeLinea = ({
  String? cuenta,
  String descripcion,
  String? areaId,
  bool esCompartido,
  String? generico,
  bool esPorMes,
  String total,
  List<String> meses,
});

/// Un monto escrito con comas de miles; null si no se lee como número.
Decimal? montoEscrito(String texto) =>
    Decimal.tryParse(texto.replaceAll(',', ''));

/// Los 12 meses escritos, o null si alguno no se lee como número. Un mes en
/// blanco vale cero, como en la API.
List<Decimal>? mesesEscritos(List<String> meses) {
  final montos = [
    for (final mes in meses) montoEscrito(mes.trim().isEmpty ? '0' : mes),
  ];
  return montos.contains(null) ? null : montos.cast<Decimal>();
}

/// La línea del formulario, o null si le falta algo para enviarse. Si
/// cuadra con las reglas de la captura lo dice la API.
LineaNueva? lineaDelFormulario(FormularioDeLinea f) {
  final descripcion = f.descripcion.trim();
  final generico = f.esCompartido ? f.generico : null;
  if (f.esCompartido && generico == null) return null;
  if ((f.cuenta, f.areaId) case (
    final String cuenta,
    final String areaId,
  ) when descripcion.isNotEmpty) {
    final linea = (
      cuenta: cuenta,
      descripcion: descripcion,
      areaId: areaId,
      generico: generico,
    );
    if (f.esPorMes) {
      final montos = mesesEscritos(f.meses);
      return montos == null
          ? null
          : (linea: linea, total: null, montos: montos);
    }
    final total = montoEscrito(f.total);
    return total == null ? null : (linea: linea, total: total, montos: null);
  }
  return null;
}
