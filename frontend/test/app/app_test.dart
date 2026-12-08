import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/app.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/navegador/hay_red.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

/// El navegador todavía tiene la cookie del refresco.
const _conLaCookie = <String, Object?>{
  ...ejemplosAcceso,
  '/auth/refresh': {
    'access_token': 'tk-nuevo',
    'correo': 'analista@ejemplo.edu',
  },
};

/// La app entera, como arranca en el navegador, con el cliente falso.
Widget _app(Map<String, Object?> respuestas) =>
    _appCon(ClienteHttpFalso(respuestas));

Widget _appCon(ClienteHttp cliente) => ProviderScope(
  overrides: [clienteHttpProvider.overrideWithValue(cliente)],
  child: const AppMaatPresupuesto(),
);

/// La app con la red que el test le va dando.
Widget _appConRed(Stream<bool> red) => ProviderScope(
  overrides: [
    clienteHttpProvider.overrideWithValue(ClienteHttpFalso(ejemplosAcceso)),
    hayRedProvider.overrideWith((ref) => red),
  ],
  child: const AppMaatPresupuesto(),
);

/// El refresco que tarda: contesta cuando el test lo deja.
class _RefrescoQueTarda extends ClienteHttpFalso {
  _RefrescoQueTarda() : super(ejemplosAcceso);

  final contesta = Completer<SesionRenovada?>();

  @override
  Future<SesionRenovada?> renovarSesion() => contesta.future;
}

void main() {
  testWidgets('mientras llega el refresco, no se abre ninguna pantalla', (
    tester,
  ) async {
    // Arrange
    final cliente = _RefrescoQueTarda();

    // Act
    await tester.pumpWidget(_appCon(cliente));
    await tester.pump();

    // Assert
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsNothing);
    cliente.contesta.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('sin la cookie del refresco, la app abre el login', (
    tester,
  ) async {
    // Act
    await tester.pumpWidget(_app(ejemplosAcceso));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets(
    'con la cookie, la app no pide entrar y sigue a elegir la empresa',
    (tester) async {
      // Act
      await tester.pumpWidget(_app(_conLaCookie));
      await tester.pumpAndSettle();

      // Assert
      expect(find.text('Iniciar sesión'), findsNothing);
      expect(
        find.text('1 empresa con acceso para analista@ejemplo.edu'),
        findsOneWidget,
      );
    },
  );

  testWidgets('si la sesión termina, la app vuelve al login', (tester) async {
    // Arrange
    await tester.pumpWidget(_app(_conLaCookie));
    await tester.pumpAndSettle();
    final contenedor = ProviderScope.containerOf(
      tester.element(find.byType(AppMaatPresupuesto)),
    );

    // Act
    contenedor.read(sesionProvider.notifier).cerrar();
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('sin red, la app abre y avisa que no hay conexión', (
    tester,
  ) async {
    // Act
    await tester.pumpWidget(_appConRed(Stream.value(false)));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('cuando vuelve la red, el aviso se va', (tester) async {
    // Arrange
    final red = StreamController<bool>();
    addTearDown(red.close);
    await tester.pumpWidget(_appConRed(red.stream));
    red.add(false);
    await tester.pumpAndSettle();
    expect(find.text('Sin conexión'), findsOneWidget);

    // Act
    red.add(true);
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Sin conexión'), findsNothing);
  });
}
