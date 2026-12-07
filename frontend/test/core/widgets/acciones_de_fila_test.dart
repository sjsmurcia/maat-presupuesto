import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'montar.dart';

/// Una fila que escribe la opacidad que les toca a sus acciones, con un
/// botón para renombrar.
Future<void> _montarFila(WidgetTester tester) => montar(
  tester,
  FilaConAcciones(
    constructor: (opacidad) => Row(
      children: [
        Text('a $opacidad'),
        BotonDeFila(icono: Symbols.edit, ayuda: 'Renombrar', alTocar: () {}),
      ],
    ),
  ),
);

Future<void> _montarBoton(WidgetTester tester, VoidCallback? alTocar) => montar(
  tester,
  BotonDeFila(icono: Symbols.edit, ayuda: 'Renombrar 5208', alTocar: alTocar),
);

void main() {
  testWidgets('FilaConAcciones, sin el puntero ni el foco, deja sus '
      'acciones a 0.28', (tester) async {
    // Arrange y Act
    await _montarFila(tester);

    // Assert
    expect(find.text('a 0.28'), findsOneWidget);
  });

  testWidgets('FilaConAcciones con el puntero encima las deja a 1, y al '
      'salir vuelven a 0.28', (tester) async {
    // Arrange
    await _montarFila(tester);
    final puntero = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await puntero.addPointer(location: tester.getCenter(find.byType(Row)));
    addTearDown(puntero.removePointer);
    await tester.pump();
    expect(find.text('a 1.0'), findsOneWidget);

    // Act
    await puntero.moveTo(tester.getBottomRight(find.byType(Scaffold)) / 2);
    await tester.pump();

    // Assert
    expect(find.text('a 0.28'), findsOneWidget);
  });

  testWidgets('FilaConAcciones con el foco en una acción las deja a 1', (
    tester,
  ) async {
    // Arrange
    await _montarFila(tester);

    // Act
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    // Assert
    expect(find.text('a 1.0'), findsOneWidget);
  });

  testWidgets('BotonDeFila lleva su ayuda como nombre y al tocarlo llama a '
      'alTocar', (tester) async {
    // Arrange
    var veces = 0;
    await _montarBoton(tester, () => veces++);

    // Act
    await tester.tap(find.byTooltip('Renombrar 5208'));

    // Assert
    expect(veces, 1);
  });

  testWidgets('BotonDeFila mide 24 por 24, para que dos quepan en la '
      'columna de acciones', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: BotonDeFila(
          icono: Symbols.edit,
          ayuda: 'Renombrar',
          alTocar: () {},
        ),
      ),
    );

    // Assert
    expect(tester.getSize(find.byType(BotonDeFila)), const Size(24, 24));
  });

  testWidgets('BotonDeFila sin alTocar se ve a 0.45 y no se puede tocar', (
    tester,
  ) async {
    // Arrange y Act
    await _montarBoton(tester, null);

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(
        of: find.byType(IconButton),
        matching: find.byType(Opacity),
      ),
    );
    expect(atenuado.opacity, 0.45);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );
  });
}
