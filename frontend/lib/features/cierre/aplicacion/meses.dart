import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/cerrar_mes.dart';

/// Cómo se ve un mes en la tira, con su rótulo.
enum EstadoDelMes {
  cerrado('CERRADO'),
  abierto('ABIERTO'),
  futuro('—');

  const EstadoDelMes(this.rotulo);

  final String rotulo;
}

/// Los 12 meses según el mes abierto de la sesión: los anteriores van
/// cerrados y los siguientes todavía no tienen foto (D46). Sin mes abierto,
/// el ejercicio tiene los 12 cerrados.
///
/// Después de cerrar aquí, la sesión sigue con el mes abierto viejo y la
/// API no dice cuál quedó abierto: ninguno se marca abierto.
List<EstadoDelMes> estadosDeLosMeses(int? mesAbierto, {int? cerradoAqui}) {
  final abierto = cerradoAqui == null ? mesAbierto : null;
  final ultimoCerrado =
      cerradoAqui ??
      switch (mesAbierto) {
        final mes? => mes - 1,
        null => DateTime.monthsPerYear,
      };
  return [
    for (var mes = 1; mes <= DateTime.monthsPerYear; mes++)
      switch (mes) {
        _ when mes <= ultimoCerrado => EstadoDelMes.cerrado,
        _ when mes == abierto => EstadoDelMes.abierto,
        _ => EstadoDelMes.futuro,
      },
  ];
}

final Provider<List<EstadoDelMes>> estadosDeLosMesesProvider =
    Provider.autoDispose((ref) {
      final resultado = ref.watch(cerrarMesProvider);
      return estadosDeLosMeses(
        ref.watch(empresaElegidaProvider)?.mesAbierto,
        cerradoAqui: resultado is MesCerrado ? resultado.mes : null,
      );
    });
