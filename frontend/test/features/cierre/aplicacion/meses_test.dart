import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/meses.dart';

const EstadoDelMes _cerrado = EstadoDelMes.cerrado;
const EstadoDelMes _futuro = EstadoDelMes.futuro;

void main() {
  test('estadosDeLosMeses con octubre abierto cierra los anteriores y deja '
      'los siguientes como futuros', () {
    // Act
    final estados = estadosDeLosMeses(10);

    // Assert
    expect(estados, [
      ...List.filled(9, _cerrado),
      EstadoDelMes.abierto,
      _futuro,
      _futuro,
    ]);
  });

  test('estadosDeLosMeses sin mes abierto tiene los 12 cerrados', () {
    // Act y Assert
    expect(estadosDeLosMeses(null), List.filled(12, _cerrado));
  });
}
