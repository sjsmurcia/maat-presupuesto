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

  test('estadosDeLosMeses después de cerrar octubre aquí no marca ningún '
      'mes abierto', () {
    // Act: la API no dice cuál quedó abierto, así que no se calcula.
    final estados = estadosDeLosMeses(10, cerradoAqui: 10);

    // Assert
    expect(estados, [...List.filled(10, _cerrado), _futuro, _futuro]);
  });
}
