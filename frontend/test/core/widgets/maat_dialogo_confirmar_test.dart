import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_dialogo_confirmar.dart';

import 'montar.dart';

const _titulo = 'Aprobar el presupuesto 2026';
const _mensaje = 'Después de aprobarlo, solo cambia con un ajuste.';

/// Abre el diálogo desde un botón y devuelve la lista donde queda su
/// respuesta cuando se cierra.
Future<List<bool>> _abrirDialogo(WidgetTester tester) async {
  final respuestas = <bool>[];
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () async => respuestas.add(
          await confirmarConDialogo(
            context,
            titulo: _titulo,
            mensaje: _mensaje,
            verbo: 'Aprobar',
          ),
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return respuestas;
}

Finder get _cajaDelDialogo => find
    .descendant(of: find.byType(Dialog), matching: find.byType(Material))
    .first;

void main() {
  testWidgets('el diálogo muestra título, mensaje, «Cancelar» y el verbo, '
      'nunca «Aceptar»', (tester) async {
    // Arrange y Act
    await _abrirDialogo(tester);

    // Assert
    expect(find.text(_titulo), findsOneWidget);
    expect(find.text(_mensaje), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Cancelar'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Aprobar'), findsOneWidget);
    expect(find.text('Aceptar'), findsNothing);
  });

  testWidgets('tocar el verbo devuelve true', (tester) async {
    // Arrange
    final respuestas = await _abrirDialogo(tester);

    // Act
    await tester.tap(find.widgetWithText(FilledButton, 'Aprobar'));
    await tester.pumpAndSettle();

    // Assert
    expect(respuestas, [true]);
  });

  testWidgets('tocar «Cancelar» devuelve false', (tester) async {
    // Arrange
    final respuestas = await _abrirDialogo(tester);

    // Act
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Assert
    expect(respuestas, [false]);
  });

  testWidgets('Esc cierra el diálogo y devuelve false', (tester) async {
    // Arrange
    final respuestas = await _abrirDialogo(tester);

    // Act
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Assert
    expect(respuestas, [false]);
    expect(find.text(_titulo), findsNothing);
  });

  testWidgets('un clic en el velo cierra el diálogo y devuelve false', (
    tester,
  ) async {
    // Arrange
    final respuestas = await _abrirDialogo(tester);

    // Act
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Assert
    expect(respuestas, [false]);
  });

  testWidgets('el velo es el token velo al 32 %', (tester) async {
    // Arrange y Act
    await _abrirDialogo(tester);

    // Assert
    final velo = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(velo.color, TokensMaat.claro.velo.withValues(alpha: 0.32));
  });

  testWidgets('el diálogo mide 460 de ancho, con padding de 20 y fondo '
      'surface', (tester) async {
    // Arrange y Act
    await _abrirDialogo(tester);

    // Assert
    final esquina = tester.getTopLeft(_cajaDelDialogo);
    expect(tester.getSize(_cajaDelDialogo).width, 460);
    expect(
      tester.getTopLeft(find.text(_titulo)) - esquina,
      const Offset(20, 20),
    );
    expect(
      tester.widget<Material>(_cajaDelDialogo).color,
      TokensMaat.claro.surface,
    );
  });
}
