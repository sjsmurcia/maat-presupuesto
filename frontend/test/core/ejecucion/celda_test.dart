import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';

void main() {
  test('Celda.desdeJson con presupuesto cero deja el porcentaje en null', () {
    // Arrange
    const json = {
      'presupuesto': '0.00',
      'real': '25.00',
      'variacion': '25.00',
      'porcentaje': null,
      'lectura': 'SOBREGIRO',
    };

    // Act
    final celda = Celda.desdeJson(json);

    // Assert
    expect(celda.porcentaje, isNull);
    expect(celda.variacion, Decimal.parse('25.00'));
  });
}
