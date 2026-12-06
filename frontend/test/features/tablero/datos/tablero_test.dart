import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';

/// El ejemplo de la empresa demo en octubre, el mes abierto.
Map<String, Object?> get _octubre =>
    ejemplosTablero.values.single! as Map<String, Object?>;

void main() {
  test('Tablero.desdeJson lee los meses de cada rango y las áreas', () {
    // Arrange y Act
    final tablero = Tablero.desdeJson(_octubre);

    // Assert
    expect(tablero.estaCerrado, isFalse);
    expect(tablero.meses, {
      Rango.mes: (desde: 10, hasta: 10),
      Rango.periodo: (desde: 9, hasta: 10),
      Rango.acumulado: (desde: 1, hasta: 10),
    });
    expect(tablero.areas.single.nombre, 'Tecnología');
  });

  test('Tablero.desdeJson lee cada cuenta con su celda de cada rango', () {
    // Arrange y Act
    final nube = Tablero.desdeJson(_octubre).areas.single.cuentas.last;

    // Assert
    final acumulado = nube.celdas[Rango.acumulado]!;
    expect((nube.cuenta, nube.nombre), ('5204', 'Servicios en la nube'));
    expect(acumulado.presupuesto, Decimal.parse('180000.00'));
    expect(acumulado.real, Decimal.parse('176400.00'));
    expect(acumulado.variacion, Decimal.parse('-3600.00'));
    expect((acumulado.porcentaje, acumulado.lectura), ('98.00', 'DENTRO'));
  });

  test('Tablero.desdeJson lee el total de una naturaleza, sin cuenta', () {
    // Arrange y Act
    final total = Tablero.desdeJson(_octubre).areas.single.totales.single;

    // Assert
    expect((total.naturaleza, total.cuenta), ('GASTO', null));
    expect(total.celdas[Rango.mes]!.real, Decimal.parse('121000.00'));
  });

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
