import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/dialogo_del_motivo.dart';

const _verbo = 'Rechazar el ajuste';

/// Abre el diálogo desde un botón y devuelve lo que da al cerrarse.
Future<Future<String?>> _abrir(WidgetTester tester) async {
  late Future<String?> motivo;
  await tester.pumpWidget(
    MaterialApp(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => motivo = pedirMotivoConDialogo(
              context,
              titulo: 'Rechazar el ajuste',
              explicacion: 'El ajuste queda rechazado, con su motivo.',
              verbo: _verbo,
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return motivo;
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo).last, matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('abierto muestra su explicación y, sin motivo, el verbo a '
      '0.45', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    expect(
      find.text('El ajuste queda rechazado, con su motivo.'),
      findsOneWidget,
    );
    expect(find.text('MOTIVO'), findsOneWidget);
    expect(_opacidadDelVerbo(tester), 0.45);
  });

  testWidgets('con un motivo, el verbo cierra el diálogo con el motivo sin '
      'espacios a los lados', (tester) async {
    // Arrange
    final motivo = await _abrir(tester);
    await tester.enterText(find.byType(TextField), '  Falta la cotización ');
    await tester.pump();

    // Act
    await tester.tap(find.text(_verbo).last);
    await tester.pumpAndSettle();

    // Assert: primero que se cerró, para no esperar un motivo que no llega.
    expect(find.text('MOTIVO'), findsNothing);
    expect(await motivo, 'Falta la cotización');
  });

  testWidgets('con el motivo en blanco, el verbo sigue a 0.45', (
    tester,
  ) async {
    // Arrange
    await _abrir(tester);

    // Act
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();

    // Assert
    expect(_opacidadDelVerbo(tester), 0.45);
  });

  testWidgets('cancelar cierra el diálogo con null', (tester) async {
    // Arrange
    final motivo = await _abrir(tester);

    // Act
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('MOTIVO'), findsNothing);
    expect(await motivo, isNull);
  });
}
