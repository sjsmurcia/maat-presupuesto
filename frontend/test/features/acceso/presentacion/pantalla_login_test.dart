import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/pantalla_login.dart';
import 'package:material_symbols_icons/symbols.dart';

const _correo = 'analista@ejemplo.edu';

const _mensajeDeCredenciales =
    'El correo o la contraseña no coinciden. Revisa los dos y vuelve a '
    'intentarlo.';

const _mensajeDeValidacion =
    'Faltan datos o no tienen la forma correcta. Revisa lo que escribiste y '
    'vuelve a intentarlo.';

/// Los dos rechazos del login: credenciales malas (D51) y campos vacíos o
/// con mala forma (todo 422 trae `mensaje`).
const _rechazos = [
  ErrorDeApi(401, _mensajeDeCredenciales),
  ErrorDeApi(422, _mensajeDeValidacion),
];

const _sesionBuena = <String, Object?>{
  '/auth/login': {
    'access_token': 'tk-demo',
    'token_type': 'bearer',
    'expires_in': 900,
  },
};

/// La app con el login y un `/empresa` de relleno, para no depender del
/// router real. Devuelve el contenedor para revisar la sesión al final.
Future<ProviderContainer> _abrirLogin(
  WidgetTester tester,
  ClienteHttpFalso cliente,
) async {
  final contenedor = ProviderContainer.test(
    overrides: [clienteHttpProvider.overrideWithValue(cliente)],
  );
  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const PantallaLogin()),
      GoRoute(path: '/empresa', builder: (_, _) => const Text('empresa')),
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

Future<void> _entrar(WidgetTester tester, String contrasena) async {
  await tester.enterText(find.byType(TextField).first, _correo);
  await tester.enterText(find.byType(TextField).last, contrasena);
  await tester.tap(find.text('Iniciar sesión'));
  await tester.pumpAndSettle();
}

TextField _campoContrasena(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).last);

TextField _campoCorreo(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).first);

Color _colorDelBorde(TextField campo) =>
    (campo.decoration!.enabledBorder! as OutlineInputBorder).borderSide.color;

/// El alto del recuadro que se ve, no el del espacio que ocupa el campo: con
/// `isDense`, el espacio mide 38 y el recuadro se ajusta al texto.
double? _altoDibujado(Finder campo) {
  double? alto;
  // El primer rectángulo redondeado es el fondo, con el mismo rect del borde.
  expect(
    campo,
    paints..something((metodo, argumentos) {
      if (metodo != #drawRRect) return false;
      alto = (argumentos.first as RRect).height;
      return true;
    }),
  );
  return alto;
}

void main() {
  testWidgets(
    'el login al abrir muestra el título, los rótulos y el botón, sin '
    'subtítulo ni pie',
    (tester) async {
      // Arrange y Act
      await _abrirLogin(tester, ClienteHttpFalso(_sesionBuena));

      // Assert
      expect(find.text('Maat Presupuesto'), findsOneWidget);
      expect(find.text('CORREO ELECTRÓNICO'), findsOneWidget);
      expect(find.text('CONTRASEÑA'), findsOneWidget);
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(
        find.text('Presupuesto por cuenta y su ejecución por área.'),
        findsNothing,
      );
      expect(
        find.text('¿No tienes acceso? Pídeselo al administrador de tu firma.'),
        findsNothing,
      );
      expect(find.text(_mensajeDeCredenciales), findsNothing);
    },
  );

  testWidgets(
    'el login al abrir dibuja los dos campos con el alto del lienzo, con o '
    'sin el ojo',
    (tester) async {
      // Arrange
      await _abrirLogin(tester, ClienteHttpFalso(_sesionBuena));

      // Act
      final altoDelCorreo = _altoDibujado(find.byType(TextField).first);
      final altoDeLaContrasena = _altoDibujado(find.byType(TextField).last);

      // Assert
      expect(altoDelCorreo, MedidasMaat.campoAcceso);
      expect(altoDeLaContrasena, MedidasMaat.campoAcceso);
    },
  );

  testWidgets(
    'el login con credenciales buenas envía correo y contraseña, guarda la '
    'sesión y va a /empresa',
    (tester) async {
      // Arrange
      final cliente = ClienteHttpFalso(_sesionBuena);
      final contenedor = await _abrirLogin(tester, cliente);

      // Act
      await _entrar(tester, 'secreta');

      // Assert
      final enviado = cliente.enviados.single;
      expect(enviado.metodo, 'POST');
      expect(enviado.ruta, '/auth/login');
      expect(enviado.cuerpo, {'email': _correo, 'password': 'secreta'});
      expect(contenedor.read(sesionProvider)!.token, 'tk-demo');
      expect(contenedor.read(sesionProvider)!.correo, _correo);
      expect(find.text('empresa'), findsOneWidget);
    },
  );

  for (final rechazo in _rechazos) {
    testWidgets(
      'el login con un ${rechazo.codigo} muestra el mensaje de la API, deja el '
      'correo y borra la contraseña',
      (tester) async {
        // Arrange
        final cliente = ClienteHttpFalso({'/auth/login': rechazo});
        final contenedor = await _abrirLogin(tester, cliente);

        // Act
        await _entrar(tester, 'equivocada');

        // Assert
        expect(find.text(rechazo.mensaje), findsOneWidget);
        expect(_campoCorreo(tester).controller!.text, _correo);
        expect(_campoContrasena(tester).controller!.text, '');
        expect(contenedor.read(sesionProvider), isNull);
        expect(find.text('empresa'), findsNothing);
      },
    );
  }

  testWidgets(
    'el login rechazado pone el borde de la contraseña en descuadre y deja el '
    'del correo como estaba',
    (tester) async {
      // Arrange
      final cliente = ClienteHttpFalso({'/auth/login': _rechazos.first});
      await _abrirLogin(tester, cliente);

      // Act
      await _entrar(tester, 'equivocada');

      // Assert
      expect(
        _colorDelBorde(_campoContrasena(tester)),
        TokensMaat.claro.descuadre,
      );
      expect(_colorDelBorde(_campoCorreo(tester)), TokensMaat.claro.borde);
    },
  );

  testWidgets('tocar ver contraseña muestra el texto oculto', (tester) async {
    // Arrange
    await _abrirLogin(tester, ClienteHttpFalso(_sesionBuena));
    expect(_campoContrasena(tester).obscureText, isTrue);

    // Act
    await tester.tap(find.byIcon(Symbols.visibility));
    await tester.pump();

    // Assert
    expect(_campoContrasena(tester).obscureText, isFalse);
  });
}
