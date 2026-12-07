import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/renombrar_con_dialogo.dart';

import 'montar.dart';

const _verbo = 'Guardar el nombre';

/// Abre el diálogo de renombrar la cuenta 5208, que hoy se llama
/// «Licencias», con [guardar], y devuelve lo que da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  Future<void> Function(String nombre)? guardar,
}) async {
  late Future<bool> renombrado;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => renombrado = renombrarConDialogo(
          context,
          titulo: 'Renombrar la cuenta 5208',
          nombre: 'Licencias',
          nota: 'El código no cambia.',
          guardar: guardar ?? (_) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return renombrado;
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo), matching: find.byType(Opacity)),
    )
    .opacity;

Future<void> _escribir(WidgetTester tester, String nombre) async {
  await tester.enterText(find.byType(TextField), nombre);
  await tester.pump();
}

void main() {
  testWidgets('empieza con el nombre de hoy y la nota, y sin cambios el '
      'verbo se ve a 0.45', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    expect(find.text('Renombrar la cuenta 5208'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Licencias'), findsOneWidget);
    expect(find.text('El código no cambia.'), findsOneWidget);
    expect(_opacidadDelVerbo(tester), 0.45);
  });

  for (final (caso, nombre, opacidad) in [
    ('vacío', '   ', 0.45),
    ('el de hoy con espacios', ' Licencias ', 0.45),
    ('uno nuevo', 'Licencias de software', 1.0),
  ]) {
    testWidgets('con un nombre $caso, el verbo se ve a $opacidad', (
      tester,
    ) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _escribir(tester, nombre);

      // Assert
      expect(_opacidadDelVerbo(tester), opacidad);
    });
  }

  testWidgets('guarda el nombre sin espacios a los lados, cierra y da true', (
    tester,
  ) async {
    // Arrange
    final guardados = <String>[];
    final renombrado = await _abrir(
      tester,
      guardar: (nombre) async => guardados.add(nombre),
    );
    await _escribir(tester, '  Licencias de software ');

    // Act
    await tester.tap(find.text(_verbo));
    await tester.pumpAndSettle();

    // Assert
    expect(guardados, ['Licencias de software']);
    expect(await renombrado, isTrue);
  });

  testWidgets('mientras va en camino, el verbo se ve a 0.45', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    await _abrir(tester, guardar: (_) => enCamino.future);
    await _escribir(tester, 'Licencias de software');

    // Act
    await tester.tap(find.text(_verbo));
    await tester.pump();

    // Assert
    expect(_opacidadDelVerbo(tester), 0.45);
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('con Enter guarda igual que con el verbo', (tester) async {
    // Arrange
    final guardados = <String>[];
    await _abrir(tester, guardar: (nombre) async => guardados.add(nombre));
    await _escribir(tester, 'Licencias de software');

    // Act
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Assert
    expect(guardados, ['Licencias de software']);
  });

  testWidgets('con «Cancelar» no guarda nada y da false', (tester) async {
    // Arrange
    final guardados = <String>[];
    final renombrado = await _abrir(
      tester,
      guardar: (nombre) async => guardados.add(nombre),
    );
    await _escribir(tester, 'Licencias de software');

    // Act
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Assert
    expect(guardados, isEmpty);
    expect(await renombrado, isFalse);
  });

  testWidgets('un rechazo de la API se lee en el diálogo y deja el nombre '
      'escrito', (tester) async {
    // Arrange
    const mensaje = 'No existe la cuenta 5208';
    await _abrir(
      tester,
      guardar: (_) async => throw const ErrorDeApi(404, mensaje),
    );
    await _escribir(tester, 'Licencias de software');

    // Act
    await tester.tap(find.text(_verbo));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'Licencias de software'),
      findsOneWidget,
    );
  });
}
