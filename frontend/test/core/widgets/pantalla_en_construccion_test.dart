import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/pantalla_en_construccion.dart';

import 'montar.dart';

const _aviso =
    'En construcción. Se arma copiando el artboard «1 · Elegir empresa» del '
    'lienzo y su sección del handoff.';

/// Una app con la pantalla en `/` y un destino de relleno, para ver adónde
/// lleva el botón sin depender del router real.
Future<void> _abrirConSiguiente(WidgetTester tester) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const PantallaEnConstruccion(
          titulo: 'Elige la empresa',
          artboard: '1 · Elegir empresa',
          siguiente: (texto: 'Seguir', ruta: '/destino'),
        ),
      ),
      GoRoute(path: '/destino', builder: (_, _) => const Text('destino')),
    ],
  );
  await tester.pumpWidget(
    MaterialApp.router(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      routerConfig: router,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la pantalla en construcción muestra el título y el aviso con '
      'su artboard', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      const PantallaEnConstruccion(
        titulo: 'Elige la empresa',
        artboard: '1 · Elegir empresa',
      ),
    );

    // Assert
    expect(find.text('Elige la empresa'), findsOneWidget);
    expect(find.text(_aviso), findsOneWidget);
  });

  testWidgets('la pantalla en construcción sin siguiente no muestra botón', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      const PantallaEnConstruccion(titulo: 'Cuentas', artboard: 'Cuentas'),
    );

    // Assert
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('tocar el botón de siguiente lleva a su ruta', (tester) async {
    // Arrange
    await _abrirConSiguiente(tester);

    // Act
    await tester.tap(find.text('Seguir'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('destino'), findsOneWidget);
    expect(find.text('Elige la empresa'), findsNothing);
  });
}
