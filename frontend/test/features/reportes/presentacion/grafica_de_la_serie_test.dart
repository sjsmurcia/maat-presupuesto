import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/grafica_de_la_serie.dart';

import '../../../core/widgets/montar.dart';

List<MesDeLaSerie> _serie(int meses) => [
  for (var mes = 1; mes <= meses; mes++)
    (
      mes: mes,
      presupuesto: Decimal.parse('128000.00'),
      real: Decimal.parse('121000.00'),
    ),
];

void main() {
  testWidgets('dice qué compara y hasta qué mes, con su leyenda', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, GraficaDeLaSerie(_serie(3)));

    // Assert
    expect(
      find.bySemanticsLabel(
        'Presupuesto vigente contra real, de enero a marzo',
      ),
      findsOneWidget,
    );
    expect(find.text('Real'), findsOneWidget);
    expect(find.text('Presupuesto vigente'), findsOneWidget);
  });

  testWidgets('con todo en cero se dibuja sin fallar', (tester) async {
    // Arrange
    final enCero = [(mes: 1, presupuesto: Decimal.zero, real: Decimal.zero)];

    // Act
    await montar(tester, GraficaDeLaSerie(enCero));

    // Assert
    expect(tester.takeException(), isNull);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
