import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';

import 'montar.dart';

/// Abre el diálogo de inactivar la cuenta 5208 con [enviar] y devuelve lo
/// que da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester,
  Future<void> Function() enviar,
) async {
  late Future<bool> enviado;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => enviado = confirmarYEnviar(
          context,
          titulo: '¿Inactivar la cuenta 5208?',
          mensaje: 'Sus líneas se quedan.',
          verbo: 'Inactivar',
          enviar: enviar,
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return enviado;
}

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pregunta con el título, el mensaje y el verbo', (tester) async {
    // Arrange y Act
    await _abrir(tester, () async {});

    // Assert
    expect(find.text('¿Inactivar la cuenta 5208?'), findsOneWidget);
    expect(find.text('Sus líneas se quedan.'), findsOneWidget);
    expect(find.text('Inactivar'), findsOneWidget);
  });

  testWidgets('con el verbo, lo manda una vez, cierra y da true', (
    tester,
  ) async {
    // Arrange
    var veces = 0;
    final enviado = await _abrir(tester, () async => veces++);

    // Act
    await _tocar(tester, 'Inactivar');

    // Assert
    expect(veces, 1);
    expect(find.text('Sus líneas se quedan.'), findsNothing);
    expect(await enviado, isTrue);
  });

  testWidgets('mientras va en camino, el verbo se ve a 0.45', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    await _abrir(tester, () => enCamino.future);

    // Act
    await tester.tap(find.text('Inactivar'));
    await tester.pump();

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(of: find.text('Inactivar'), matching: find.byType(Opacity)),
    );
    expect(atenuado.opacity, 0.45);
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('un rechazo de la API se lee en el diálogo, tal cual', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'La cuenta 52 tiene cuentas activas debajo: 5201';
    await _abrir(tester, () async => throw const ErrorDeApi(409, mensaje));

    // Act
    await _tocar(tester, 'Inactivar');

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(find.text('Sus líneas se quedan.'), findsOneWidget);
  });

  testWidgets('con «Cancelar» no manda nada y da false', (tester) async {
    // Arrange
    var veces = 0;
    final enviado = await _abrir(tester, () async => veces++);

    // Act
    await _tocar(tester, 'Cancelar');

    // Assert
    expect(veces, 0);
    expect(await enviado, isFalse);
  });
}
