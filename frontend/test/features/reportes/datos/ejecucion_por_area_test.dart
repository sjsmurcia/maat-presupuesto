import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejemplos_reportes.dart';

/// Tecnología en octubre, el ejemplo de la empresa demo.
EjecucionPorArea get _octubre => EjecucionPorArea.desdeJson(
  ejemplosReportes.values.first! as Map<String, Object?>,
);

NaturalezaDelReporte get _gastos => _octubre.naturalezas.single;

void main() {
  test(
    'EjecucionPorArea.desdeJson lee el mes, las áreas y el área elegida',
    () {
      // Arrange y Act
      final reporte = _octubre;

      // Assert
      expect((reporte.mes, reporte.estaCerrado), (10, false));
      expect(reporte.areas.single.nombre, 'Tecnología');
      expect(reporte.areaId, reporte.areas.single.id);
    },
  );

  test('NaturalezaDelReporte.desdeJson lee el total del mes y el del '
      'acumulado', () {
    // Arrange y Act
    final total = _gastos.total;

    // Assert
    expect(total.keys, [RangoDelReporte.mes, RangoDelReporte.acumulado]);
    expect(total[RangoDelReporte.acumulado]!.real, Decimal.parse('1249900.00'));
    expect(total[RangoDelReporte.acumulado]!.porcentaje, '97.65');
  });

  test('NaturalezaDelReporte.desdeJson lee la serie de enero al mes', () {
    // Arrange y Act
    final serie = _gastos.serie;

    // Assert
    expect([for (final mes in serie) mes.mes], [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(serie.last.presupuesto, Decimal.parse('128000.00'));
    expect(serie.last.real, Decimal.parse('121000.00'));
  });

  test('NaturalezaDelReporte.desdeJson deja las mayores variaciones en el '
      'orden de la API, con su celda del mes (D136)', () {
    // Arrange y Act
    final mayores = _gastos.mayoresVariaciones;

    // Assert
    expect([for (final cuenta in mayores) cuenta.cuenta], ['5101', '5204']);
    expect(mayores.first.nombre, 'Sueldos y salarios');
    expect(mayores.first.celda.variacion, Decimal.parse('-11500.00'));
    expect(mayores.first.celda.lectura, 'SUBEJECUCION');
  });

  test('CuentaDelReporte.desdeJson lee la celda del mes y la del '
      'acumulado', () {
    // Arrange y Act
    final nube = _gastos.cuentas.last;

    // Assert
    expect((nube.cuenta, nube.nombre), ('5204', 'Servicios en la nube'));
    expect(nube.celdas[RangoDelReporte.mes]!.lectura, 'SOBREGIRO');
    expect(
      nube.celdas[RangoDelReporte.acumulado]!.variacion,
      Decimal.parse('-3600.00'),
    );
  });

  test('EjecucionPorArea.desdeJson sin nada que comparar no trae área ni '
      'naturalezas', () {
    // Arrange
    final json = {
      'mes': 3,
      'cerrado': true,
      'areas': <Object?>[],
      'area_id': null,
      'naturalezas': <Object?>[],
    };

    // Act
    final reporte = EjecucionPorArea.desdeJson(json);

    // Assert
    expect(reporte.areaId, isNull);
    expect(reporte.areas, isEmpty);
    expect(reporte.naturalezas, isEmpty);
  });
}
