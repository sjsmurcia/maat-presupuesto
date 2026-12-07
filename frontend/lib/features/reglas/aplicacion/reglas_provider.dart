import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/reglas/datos/bases_api.dart';
import 'package:maat_presupuesto/features/reglas/datos/receptor.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/datos/reglas_api.dart';

/// La empresa y el ejercicio que van en las rutas.
typedef EjercicioDeLaEmpresa = ({String empresaId, int anio});

/// Las versiones de un genérico y una cuenta: una regla por gasto (D42).
class ReglaDeUnGasto {
  const ReglaDeUnGasto(this.versiones);

  /// En el orden de la API: por mes y, en el mismo mes, la vigente primero.
  final List<VersionDeRegla> versiones;

  String get generico => versiones.first.generico;
  String get cuenta => versiones.first.cuenta;
  String get clave => _claveDe(versiones.first);

  Iterable<VersionDeRegla> get vigentes =>
      versiones.where((version) => !version.estaReemplazada);
}

class ReglasDelEjercicio {
  const ReglasDelEjercicio({
    required this.reglas,
    required this.nombresDeBases,
  });

  final List<ReglaDeUnGasto> reglas;

  /// Un pedazo trae solo el id de su base: el nombre sale de aquí.
  final Map<String, String> nombresDeBases;
}

final FutureProviderFamily<ReglasDelEjercicio, EjercicioDeLaEmpresa>
reglasDelEjercicioProvider = FutureProvider.autoDispose
    .family<ReglasDelEjercicio, EjercicioDeLaEmpresa>((ref, ejercicio) async {
      final (:empresaId, :anio) = ejercicio;
      final reglasApi = ref.watch(reglasApiProvider);
      final basesApi = ref.watch(basesApiProvider);
      final versiones = await reglasApi.listarVersiones(empresaId, anio);
      final bases = await basesApi.listarBases(empresaId, anio);
      return ReglasDelEjercicio(
        reglas: agruparPorGasto(versiones),
        nombresDeBases: {for (final base in bases) base.id: base.nombre},
      );
    });

/// Los centros que pueden recibir de una regla, para el editor (D81 y D86).
final FutureProviderFamily<List<Receptor>, String> receptoresProvider =
    FutureProvider.autoDispose.family<List<Receptor>, String>(
      (ref, empresaId) =>
          ref.watch(reglasApiProvider).listarReceptores(empresaId),
      retry: (_, _) => null,
    );

/// De dónde se elige el gasto de una regla nueva: cada código con su nombre.
typedef OpcionesDeLaReglaNueva = ({
  Map<String, String> genericos,
  Map<String, String> cuentas,
});

/// Los genéricos activos y las cuentas que se reparten (D12, D85 y D86). Se
/// piden uno tras otro: con `.wait`, un `ErrorDeApi` llegaría envuelto.
final FutureProviderFamily<OpcionesDeLaReglaNueva, String>
opcionesDeLaReglaNuevaProvider = FutureProvider.autoDispose
    .family<OpcionesDeLaReglaNueva, String>((ref, empresaId) async {
      final api = ref.watch(reglasApiProvider);
      final genericos = await api.listarGenericos(empresaId);
      final cuentas = await api.listarCuentasQueSeReparten(empresaId);
      return (genericos: genericos, cuentas: cuentas);
    }, retry: (_, _) => null);

/// Junta las versiones de cada genérico y cuenta, en el orden en que llegan.
List<ReglaDeUnGasto> agruparPorGasto(List<VersionDeRegla> versiones) {
  final porGasto = <String, List<VersionDeRegla>>{};
  for (final version in versiones) {
    porGasto.putIfAbsent(_claveDe(version), () => []).add(version);
  }
  return [for (final grupo in porGasto.values) ReglaDeUnGasto(grupo)];
}

String _claveDe(VersionDeRegla version) =>
    '${version.generico}/${version.cuenta}';
