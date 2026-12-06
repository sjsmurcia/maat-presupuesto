import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';

import '../respuestas.dart';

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

  test('AreaDelTablero.desdeJson lee cada aviso con su motivo y lo de cada '
      'rango (D110)', () {
    // Arrange
    final json = area(
      'adm',
      'Administración',
      avisos: [aviso('CC-1910', '5202', 'SIN_REGLA')],
    );

    // Act
    final leido = AreaDelTablero.desdeJson(json).avisos.single;

    // Assert
    expect(
      (leido.generico, leido.cuenta, leido.motivo),
      ('CC-1910', '5202', 'SIN_REGLA'),
    );
    expect(leido.montos[Rango.mes], (
      presupuesto: Decimal.parse('400.00'),
      real: Decimal.parse('500.00'),
    ));
    expect(leido.montos[Rango.acumulado]!.real, Decimal.parse('2650.00'));
  });

  test('AreaDelTablero.desdeJson lee el total con sus sub-áreas por '
      'naturaleza (D109)', () {
    // Arrange
    final tecnologia = (_octubre['areas']! as List<Object?>).single! as Json;
    final json = area(
      'com',
      'Comercial',
      conSubAreas: (tecnologia['totales']! as List<Object?>).cast<Json>(),
    );

    // Act
    final conSubAreas = AreaDelTablero.desdeJson(json).totalesConSubAreas!;

    // Assert
    expect(conSubAreas.single.naturaleza, 'GASTO');
    expect(
      conSubAreas.single.celdas[Rango.mes]!.real,
      Decimal.parse('121000.00'),
    );
  });

  test('AreaDelTablero.desdeJson sin sub-áreas deja su total en null', () {
    // Arrange y Act
    final area = Tablero.desdeJson(_octubre).areas.single;

    // Assert
    expect(area.totalesConSubAreas, isNull);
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
