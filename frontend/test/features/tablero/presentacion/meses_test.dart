import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/meses.dart';

void main() {
  test('nombreDelMes da el nombre del mes, de 1 a 12', () {
    // Arrange, Act y Assert
    expect([nombreDelMes(1), nombreDelMes(10)], ['Enero', 'Octubre']);
  });

  test('rotuloDeMeses muestra un rango por sus meses (D57)', () {
    // Arrange, Act y Assert
    expect(rotuloDeMeses((desde: 9, hasta: 10)), 'sep–oct');
  });

  test('rotuloDeMeses de un solo mes da su nombre', () {
    // Arrange, Act y Assert
    expect(rotuloDeMeses((desde: 1, hasta: 1)), 'enero');
  });
}
