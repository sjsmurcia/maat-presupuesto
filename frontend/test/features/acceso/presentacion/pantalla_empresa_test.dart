import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/pantalla_empresa.dart';

import '../../../core/montar_pantalla.dart';

const _correo = 'analista@ejemplo.edu';

/// La pantalla con la sesión ya iniciada y sin empresa, y un `/tablero` y un
/// `/login` de relleno. Devuelve el contenedor para revisar la sesión.
Future<ProviderContainer> _abrirEmpresa(
  WidgetTester tester,
  ClienteHttpFalso cliente,
) async {
  final contenedor = ProviderContainer.test(
    overrides: [clienteHttpProvider.overrideWithValue(cliente)],
  );
  contenedor
      .read(sesionProvider.notifier)
      .iniciar(token: 'tk-prueba', correo: _correo);
  final router = GoRouter(
    initialLocation: '/empresa',
    routes: [
      GoRoute(path: '/empresa', builder: (_, _) => const PantallaEmpresa()),
      GoRoute(path: '/tablero', builder: (_, _) => const Text('tablero')),
      GoRoute(path: '/login', builder: (_, _) => const Text('login')),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: contenedor,
      child: MaterialApp.router(
        theme: temaMaat(TokensMaat.claro, Brightness.light),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return contenedor;
}

void main() {
  testWidgets('la pantalla con las empresas del falso muestra cada una con '
      'sus iniciales, su rol y su ejercicio', (tester) async {
    // Arrange y Act
    await _abrirEmpresa(tester, ClienteHttpFalso(ejemplosAcceso));

    // Assert
    expect(find.text('Elige la empresa'), findsOneWidget);
    expect(find.text('1 empresa con acceso para $_correo'), findsOneWidget);
    expect(find.text('ED'), findsOneWidget);
    expect(find.text('Empresa Demo'), findsOneWidget);
    expect(
      find.text('Analista de presupuesto · presupuesto 2026 en BORRADOR'),
      findsOneWidget,
    );
  });

  testWidgets('la pantalla con dos empresas las cuenta en plural', (
    tester,
  ) async {
    // Arrange
    final demo = (ejemplosAcceso['/empresas']! as List<Object?>).single;
    final otra = {...demo! as Map<String, Object?>, 'id': 'emp-otra'};

    // Act
    await _abrirEmpresa(
      tester,
      ClienteHttpFalso({
        '/empresas': [demo, otra],
      }),
    );

    // Assert
    expect(find.text('2 empresas con acceso para $_correo'), findsOneWidget);
  });

  testWidgets('tocar una empresa la deja en la sesión con sus permisos y su '
      'mes abierto, y va a /tablero', (tester) async {
    // Arrange
    final contenedor = await _abrirEmpresa(
      tester,
      ClienteHttpFalso(ejemplosAcceso),
    );

    // Act
    await tester.tap(find.text('Empresa Demo'));
    await tester.pumpAndSettle();

    // Assert
    final empresa = contenedor.read(empresaElegidaProvider)!;
    expect(empresa.id, idEmpresaDemo);
    expect(empresa.permisos, permisosDelAnalista);
    expect(empresa.mesAbierto, mesAbiertoDemo);
    expect(find.text('tablero'), findsOneWidget);
  });
}
