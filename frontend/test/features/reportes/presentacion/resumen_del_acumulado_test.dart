import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/resumen_del_acumulado.dart';

import '../../../core/widgets/montar.dart';

Celda _celda(String presupuesto, String real, String variacion) =>
    Celda.desdeJson({
      'presupuesto': presupuesto,
      'real': real,
      'variacion': variacion,
      'porcentaje': '97.65',
      'lectura': 'DENTRO',
    });

final Map<RangoDelReporte, Celda> _total = {
  RangoDelReporte.mes: _celda('128000.00', '121000.00', '-7000.00'),
  RangoDelReporte.acumulado: _celda('1280000.00', '1249900.00', '-30100.00'),
};

void main() {
  testWidgets('muestra el acumulado y no el mes, con la variación negativa '
      'entre paréntesis', (tester) async {
    // Arrange y Act
    await montar(tester, ResumenDelAcumulado(_total, mes: 10));

    // Assert
    expect(find.text('ACUMULADO DE ENERO A OCTUBRE'), findsOneWidget);
    expect(find.text('1,280,000.00'), findsOneWidget);
    expect(find.text('1,249,900.00'), findsOneWidget);
    expect(find.text('(30,100.00)'), findsOneWidget);
    expect(find.text('128,000.00'), findsNothing);
  });

  testWidgets('lleva lo ejecutado con su lectura en palabras', (tester) async {
    // Arrange y Act
    await montar(tester, ResumenDelAcumulado(_total, mes: 10));

    // Assert
    expect(find.textContaining('DENTRO'), findsOneWidget);
  });

  test('tituloDelAcumulado en enero no dice «de enero a enero»', () {
    // Arrange, Act y Assert
    expect(tituloDelAcumulado(1), 'Acumulado de enero');
    expect(tituloDelAcumulado(3), 'Acumulado de enero a marzo');
  });
}
