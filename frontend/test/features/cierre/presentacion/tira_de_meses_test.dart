import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/pantalla_cierre.dart';

import '../../../core/montar_pantalla.dart';

Future<void> _montar(WidgetTester tester) async {
  await montarPantalla(
    tester,
    const PantallaCierre(),
    respuestas: ejemplosCierre,
  );
  await tester.pumpAndSettle();
}

double _opacidadDe(WidgetTester tester, String mes) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(mes), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('la tira con octubre abierto: nueve cerrados, el abierto y dos '
      'futuros a 0.6', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
    expect(find.text('CERRADO'), findsNWidgets(9));
    expect(find.text('ABIERTO'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect((_opacidadDe(tester, 'Oct'), _opacidadDe(tester, 'Nov')), (1, 0.6));
  });

  testWidgets('elegir septiembre muestra su foto guardada, de solo lectura', (
    tester,
  ) async {
    // Arrange
    await _montar(tester);

    // Act
    await tester.tap(find.text('Sep'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('SEPTIEMBRE 2026 · CERRADO'), findsOneWidget);
    expect(
      find.text(
        'Septiembre 2026 está cerrado. Su foto del cierre ya no se modifica: '
        'cambiar una regla o un área después no la reescribe, y su real ya '
        'no se reemplaza.',
      ),
      findsOneWidget,
    );
    expect(find.text('Foto del cierre'), findsOneWidget);
    expect(find.text('CC-1910 · cuenta 5202'), findsOneWidget);
    expect(find.text('8,900.00'), findsOneWidget);
    expect(find.text('9,550.00'), findsOneWidget);
    expect(find.textContaining('Cerrar'), findsNothing);
  });

  testWidgets('tocar un mes futuro no lo elige', (tester) async {
    // Arrange
    await _montar(tester);

    // Act
    await tester.tap(find.text('Nov'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
  });
}
