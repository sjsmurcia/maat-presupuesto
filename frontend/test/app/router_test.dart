import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/barra_lateral.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/app/router.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

import '../core/montar_pantalla.dart';

/// El cliente real lee `Uri.base.origin`, que en un test no es una página.
Widget _app(String inicio) => ProviderScope(
  overrides: [
    clienteHttpProvider.overrideWithValue(ClienteHttpFalso(const {})),
  ],
  child: MaterialApp.router(
    theme: temaMaat(TokensMaat.claro, Brightness.light),
    routerConfig: crearRouter(inicio: inicio),
  ),
);

/// La app con la sesión iniciada y la empresa demo ya elegida.
Widget _appConEmpresa(String inicio) {
  final contenedor = ProviderContainer.test(
    overrides: [
      clienteHttpProvider.overrideWithValue(ClienteHttpFalso(const {})),
    ],
  );
  contenedor.read(sesionProvider.notifier)
    ..iniciar(token: 'tk-prueba', correo: 'analista@ejemplo.edu')
    ..elegirEmpresa(empresaDePrueba);
  return UncontrolledProviderScope(
    container: contenedor,
    child: MaterialApp.router(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      routerConfig: crearRouter(inicio: inicio),
    ),
  );
}

void main() {
  for (final destino in Destino.values) {
    testWidgets('la ruta ${destino.ruta} abre su pantalla con la barra', (
      tester,
    ) async {
      // Arrange y Act: con la empresa del analista, que ve todos, y en el
      // tamaño del lienzo, porque con empresa las pantallas ya tienen datos.
      tester.view
        ..physicalSize = const Size(1440, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_appConEmpresa(destino.ruta));
      await tester.pumpAndSettle();

      // Assert: el título está en la barra y en la pantalla.
      expect(find.byType(BarraLateral), findsOneWidget);
      expect(find.text(destino.titulo), findsWidgets);
    });
  }

  testWidgets('el login va sin barra lateral', (tester) async {
    await tester.pumpWidget(_app('/login'));
    await tester.pumpAndSettle();

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.byType(BarraLateral), findsNothing);
  });

  testWidgets('la barra del cascarón muestra la empresa de la sesión', (
    tester,
  ) async {
    // Arrange y Act
    await tester.pumpWidget(_appConEmpresa(Destino.tablero.ruta));
    await tester.pumpAndSettle();

    // Assert
    expect(
      find.descendant(
        of: find.byType(BarraLateral),
        matching: find.text('Empresa Demo'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('la barra del cascarón muestra quién tiene la sesión y su rol', (
    tester,
  ) async {
    // Arrange y Act
    await tester.pumpWidget(_appConEmpresa(Destino.tablero.ruta));
    await tester.pumpAndSettle();

    // Assert
    final barra = find.byType(BarraLateral);
    expect(
      find.descendant(of: barra, matching: find.text('analista@ejemplo.edu')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: barra,
        matching: find.text('Analista de presupuesto'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('tocar la empresa de la barra lleva a elegir otra', (
    tester,
  ) async {
    // Arrange
    await tester.pumpWidget(_appConEmpresa(Destino.tablero.ruta));
    await tester.pumpAndSettle();

    // Act
    await tester.tap(find.text('Empresa Demo'));
    await tester.pumpAndSettle();

    // Assert: la elección de empresa va sin barra.
    expect(find.text('Elige la empresa'), findsOneWidget);
    expect(find.byType(BarraLateral), findsNothing);
  });

  testWidgets('tocar un destino de la barra lleva a su pantalla', (
    tester,
  ) async {
    // Arrange
    await tester.pumpWidget(_app(Destino.tablero.ruta));
    await tester.pumpAndSettle();

    // Act
    await tester.tap(find.text('Cierre del mes'));
    await tester.pumpAndSettle();

    // Assert: el título aparece en la barra y en la pantalla.
    expect(find.text('Cierre del mes'), findsNWidgets(2));
  });

  for (final (ruta, haySesion, destino) in [
    ('/tablero', false, '/login'),
    ('/empresa', false, '/login'),
    ('/login', false, null),
    ('/login', true, '/empresa'),
    ('/tablero', true, null),
  ]) {
    final cuando = haySesion ? 'con sesión' : 'sin sesión';
    test('redirigirPorSesion de $ruta $cuando va a ${destino ?? ruta}', () {
      // Act
      final redirigida = redirigirPorSesion(ruta, haySesion: haySesion);

      // Assert
      expect(redirigida, destino);
    });
  }
}
