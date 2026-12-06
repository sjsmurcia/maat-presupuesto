import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';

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
List<EstadoDelMes> estadosDeLosMeses(int? mesAbierto) {
  final ultimoCerrado = switch (mesAbierto) {
    final mes? => mes - 1,
    null => DateTime.monthsPerYear,
  };
  return [
    for (var mes = 1; mes <= DateTime.monthsPerYear; mes++)
      switch (mes) {
        _ when mes <= ultimoCerrado => EstadoDelMes.cerrado,
        _ when mes == mesAbierto => EstadoDelMes.abierto,
        _ => EstadoDelMes.futuro,
      },
  ];
}

final Provider<List<EstadoDelMes>> estadosDeLosMesesProvider =
    Provider.autoDispose(
      (ref) => estadosDeLosMeses(ref.watch(empresaElegidaProvider)?.mesAbierto),
    );
