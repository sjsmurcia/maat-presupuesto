import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';
import 'package:maat_presupuesto/features/real/datos/vista_previa.dart';

void main() {
  test('VistaPrevia.desdeJson lee las cifras, el total como Decimal y los '
      'errores con su fila', () {
    // Act
    final vista = VistaPrevia.desdeJson(vistaPreviaConErrores);

    // Assert
    expect(
      (vista.mes, vista.movimientos, vista.ignoradas, vista.total),
      (10, 1305, 214, Decimal.parse('4790112.35')),
    );
    expect(vista.errores.length, 7);
    expect(
      (vista.errores.first.fila, vista.errores.first.mensaje),
      (14, 'La cuenta 5299 no está en el catálogo'),
    );
    expect(vista.tieneErrores, isTrue);
  });

  test('VistaPrevia.desdeJson sin errores no tiene errores', () {
    // Act
    final vista = VistaPrevia.desdeJson(vistaPreviaSinErrores);

    // Assert
    expect(vista.tieneErrores, isFalse);
  });
}
