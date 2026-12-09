import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/pantalla_empresa.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/montar_pantalla.dart';

const _correo = 'analista@ejemplo.edu';

const _vencida = ErrorDeApi(401, 'La sesión venció. Vuelve a entrar.');

/// La empresa demo vista por su administrador, que puede crear otras (D135).
/// No es `const`: un mapa constante no puede repetir las claves del spread.
final Map<String, Object?> _delAdministrador = {
  ...empresaDemoDeEjemplo,
  'rol': {'codigo': 'administrador', 'nombre': 'Administrador'},
  'permisos': ['empresas.crear', 'tablero.ver'],
};

/// Un falso con la lista que crece al crear una empresa, como la API; o que
/// rechaza la empresa nueva con [rechazo].
ClienteHttpFalso _falsoQueCrea({ErrorDeApi? rechazo}) {
  final empresas = <Object?>[_delAdministrador];
  return ClienteHttpFalso({
    '/empresas': (Object? cuerpo) {
      if (cuerpo == null) return [...empresas];
      if (rechazo != null) return rechazo;
      final nombre = (cuerpo as Map<String, Object?>)['nombre'];
      final nueva = {..._delAdministrador, 'id': 'emp-nueva', 'nombre': nombre};
      empresas.add(nueva);
      return nueva;
    },
  });
}

/// Abre «Nueva empresa», escribe el nombre y toca el verbo del diálogo.
Future<void> _crearEmpresa(WidgetTester tester, String nombre) async {
  await tester.tap(find.text('Nueva empresa'));
  await tester.pumpAndSettle();
  final campo = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(campo, nombre);
  await tester.pump();
  await tester.tap(find.text('Crear la empresa'));
  await tester.pumpAndSettle();
}

/// Cuenta los pedidos: Riverpod reintenta solo lo que falla, salvo que el
/// provider diga otra cosa.
class _FalsoQueCuenta extends ClienteHttpFalso {
  _FalsoQueCuenta(super._respuestas);

  int pedidos = 0;

  @override
  Future<Object?> obtener(
    String ruta, {
    Map<String, String> parametros = const {},
  }) {
    pedidos++;
    return super.obtener(ruta, parametros: parametros);
  }
}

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
      find.text('Analista de presupuesto · octubre 2026 ABIERTO'),
      findsOneWidget,
    );
  });

  testWidgets('la pantalla con dos empresas las cuenta en plural', (
    tester,
  ) async {
    // Arrange
    const demo = empresaDemoDeEjemplo;
    final otra = {...demo, 'id': 'emp-otra'};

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

  testWidgets('un error de la API muestra su mensaje tal cual', (
    tester,
  ) async {
    // Arrange y Act
    await _abrirEmpresa(tester, ClienteHttpFalso({'/empresas': _vencida}));

    // Assert
    expect(find.text('No se pudieron cargar tus empresas'), findsOneWidget);
    expect(find.text(_vencida.mensaje), findsOneWidget);
  });

  testWidgets('un error de la API no se reintenta solo: lo decide el usuario', (
    tester,
  ) async {
    // Arrange
    final cliente = _FalsoQueCuenta({'/empresas': _vencida});

    // Act
    await _abrirEmpresa(tester, cliente);

    // Assert
    expect(cliente.pedidos, 1);
  });

  testWidgets('reintentar después de un error vuelve a pedir la lista', (
    tester,
  ) async {
    // Arrange: el falso lee el mapa en cada llamada.
    final respuestas = <String, Object?>{'/empresas': _vencida};
    await _abrirEmpresa(tester, ClienteHttpFalso(respuestas));
    respuestas['/empresas'] = [empresaDemoDeEjemplo];

    // Act
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Empresa Demo'), findsOneWidget);
    expect(find.text(_vencida.mensaje), findsNothing);
  });

  testWidgets('la pantalla sin empresas muestra el estado con candado', (
    tester,
  ) async {
    // Arrange y Act
    await _abrirEmpresa(tester, ClienteHttpFalso({'/empresas': <Object?>[]}));

    // Assert
    expect(find.byIcon(Symbols.lock), findsOneWidget);
    expect(find.text('Tu usuario no tiene empresas asignadas'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });

  testWidgets('escribir en la búsqueda deja solo las empresas con ese nombre', (
    tester,
  ) async {
    // Arrange
    const demo = empresaDemoDeEjemplo;
    final otra = {...demo, 'nombre': 'Instituto Ejemplo'};
    await _abrirEmpresa(
      tester,
      ClienteHttpFalso({
        '/empresas': [demo, otra],
      }),
    );

    // Act
    await tester.enterText(find.byType(TextField), 'INSTI');
    await tester.pump();

    // Assert
    expect(find.text('Instituto Ejemplo'), findsOneWidget);
    expect(find.text('Empresa Demo'), findsNothing);
  });

  testWidgets('cerrar sesión avisa a la API, limpia la sesión y va a /login', (
    tester,
  ) async {
    // Arrange
    final cliente = ClienteHttpFalso(ejemplosAcceso);
    final contenedor = await _abrirEmpresa(tester, cliente);

    // Act
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '/auth/logout'));
    expect(contenedor.read(sesionProvider), isNull);
    expect(find.text('login'), findsOneWidget);
  });

  testWidgets('sin empresas.crear en ninguna empresa no se ve «Nueva '
      'empresa»', (tester) async {
    // Arrange y Act: el analista de la demo no es administrador
    await _abrirEmpresa(tester, ClienteHttpFalso(ejemplosAcceso));

    // Assert
    expect(find.text('Nueva empresa'), findsNothing);
  });

  testWidgets('con empresas.crear en alguna empresa se ve «Nueva empresa»', (
    tester,
  ) async {
    // Arrange y Act
    await _abrirEmpresa(tester, _falsoQueCrea());

    // Assert
    expect(find.text('Nueva empresa'), findsOneWidget);
  });

  testWidgets('crear una empresa manda su nombre sin espacios y vuelve a '
      'pedir la lista, que ya la trae', (tester) async {
    // Arrange
    final cliente = _falsoQueCrea();
    await _abrirEmpresa(tester, cliente);

    // Act
    await _crearEmpresa(tester, '  Empresa Nueva ');

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '/empresas'));
    expect(enviado.cuerpo, {'nombre': 'Empresa Nueva'});
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('2 empresas con acceso para $_correo'), findsOneWidget);
    expect(find.text('Empresa Nueva'), findsOneWidget);
  });

  testWidgets('si la API rechaza la empresa, su mensaje se lee en el '
      'diálogo, que sigue abierto', (tester) async {
    // Arrange
    const rechazo = ErrorDeApi(
      403,
      'Te falta el permiso empresas.crear: solo un administrador crea '
      'empresas',
    );
    await _abrirEmpresa(tester, _falsoQueCrea(rechazo: rechazo));

    // Act
    await _crearEmpresa(tester, 'Empresa Nueva');

    // Assert
    expect(find.text(rechazo.mensaje), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
  });
}
