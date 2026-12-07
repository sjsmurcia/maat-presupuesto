import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/pantalla_usuarios.dart';

import '../../../core/montar_pantalla.dart';

const _empresa = '/empresas/emp-demo';
const TokensMaat _t = TokensMaat.claro;

/// Un usuario como lo manda `GET /empresas/{e}/usuarios`.
Map<String, Object?> _usuario(String email, {bool activo = true}) => {
  'id': 'usr-$email',
  'email': email,
  'rol': {'id': 'rol-1', 'codigo': 'analista', 'nombre': 'Analista'},
  'areas': null,
  'activo': activo,
};

const _responsable = 'responsable@ejemplo.edu';
const _inactivo = 'b@ejemplo.edu';

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

int _lecturasDeLaLista(ClienteHttpFalso cliente) =>
    cliente.leidas.where((ruta) => ruta == '$_empresa/usuarios').length;

Finder _campo(String rotulo) => find.descendant(
  of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
  matching: find.byType(TextField),
);

/// Da de alta a [email] como analista desde «Nuevo usuario».
Future<void> _darDeAlta(WidgetTester tester, String email) async {
  await _tocar(tester, find.text('Nuevo usuario'));
  await tester.enterText(_campo('Correo'), email);
  await tester.enterText(_campo('Contraseña inicial'), 'dieciseis-letras');
  await tester.pump();
  await _tocar(tester, find.byType(DropdownButton<String>));
  await _tocar(tester, find.text('Analista de presupuesto').last);
  await _tocar(tester, find.text('Dar de alta'));
}

Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  Object? usuarios,
  Set<String> permisos = permisosDelAnalista,
  Map<String, Object?> otras = const {},
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaUsuarios(),
    empresa: empresaCon(permisos: permisos),
    respuestas: {
      ...ejemplosUsuarios,
      '$_empresa/areas': areasDemo,
      '$_empresa/usuarios': ?usuarios,
      ...otras,
    },
  );
  await tester.pumpAndSettle();
  return cliente;
}

void main() {
  testWidgets('con datos, cada fila trae el correo, el rol y sus áreas', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('responsable@ejemplo.edu'), findsOneWidget);
    expect(find.text('Responsable de área'), findsOneWidget);
    expect(find.text('Tecnología'), findsOneWidget);
    expect(find.text('Analista de presupuesto'), findsNWidgets(2));
    expect(find.text('CORREO'), findsOneWidget);
  });

  testWidgets('con datos, un usuario sin áreas las ve Todas', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: los dos analistas
    expect(find.text('Todas'), findsNWidgets(2));
  });

  testWidgets('con datos, el acceso inactivo va apagado y con su chip', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      usuarios: [
        _usuario('activo@ejemplo.edu'),
        _usuario('inactivo@ejemplo.edu', activo: false),
      ],
    );

    // Assert
    final estilo = tester.widget<Text>(find.text('inactivo@ejemplo.edu')).style;
    expect(estilo!.color, _t.inmutable);
    expect(
      tester.widget<Text>(find.text('activo@ejemplo.edu')).style!.color,
      _t.texto,
    );
    expect(find.text('INACTIVO'), findsOneWidget);
  });

  for (final (caso, usuarios, resumen) in [
    ('todos activos', [_usuario('a@ejemplo.edu')], '1 usuario'),
    (
      'con inactivos',
      [
        _usuario('a@ejemplo.edu'),
        _usuario('b@ejemplo.edu', activo: false),
        _usuario('c@ejemplo.edu', activo: false),
      ],
      '3 usuarios · 2 inactivos',
    ),
  ]) {
    testWidgets('con datos y $caso, la cabecera dice $resumen', (
      tester,
    ) async {
      // Arrange y Act
      await _montar(tester, usuarios: usuarios);

      // Assert
      expect(find.text(resumen), findsOneWidget);
    });
  }

  testWidgets('cambiar el rol desde la fila lo manda por PATCH y vuelve a '
      'pedir la lista', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip('Cambiar el rol de $_responsable'));
    await _tocar(tester, find.byType(DropdownButton<String>));
    await _tocar(tester, find.text('Analista de presupuesto').last);

    // Act
    await _tocar(tester, find.text('Guardar'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_empresa/usuarios/usr-responsable');
    expect(enviado.cuerpo, {'rol_id': 'rol-analista', 'areas': <String>[]});
    expect(_lecturasDeLaLista(cliente), 2);
  });

  testWidgets('con «Cancelar» en el diálogo, la lista no se vuelve a pedir', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip('Cambiar el rol de $_responsable'));

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(cliente.enviados, isEmpty);
    expect(_lecturasDeLaLista(cliente), 1);
  });

  testWidgets('dar de alta un correo nuevo lo manda por POST, vuelve a pedir '
      'la lista y no avisa nada', (tester) async {
    // Arrange
    final cliente = await _montar(tester);

    // Act
    await _darDeAlta(tester, 'nueva@ejemplo.edu');

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '$_empresa/usuarios'));
    expect(enviado.cuerpo, {
      'email': 'nueva@ejemplo.edu',
      'password': 'dieciseis-letras',
      'rol_id': 'rol-analista',
      'areas': <String>[],
    });
    expect(_lecturasDeLaLista(cliente), 2);
    expect(find.byType(MaatBanner), findsNothing);
  });

  testWidgets('dar de alta un correo que ya tenía cuenta avisa que sigue con '
      'su contraseña', (tester) async {
    // Arrange
    await _montar(tester);

    // Act
    await _darDeAlta(tester, 'otra.empresa@ejemplo.edu');

    // Assert
    expect(
      find.text(
        'otra.empresa@ejemplo.edu ya tenía cuenta: recibió el acceso a esta '
        'empresa y sigue entrando con su contraseña. La contraseña inicial no '
        'se usó.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('con «Cancelar» en el alta, la lista no se vuelve a pedir', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Nuevo usuario'));

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(cliente.enviados, isEmpty);
    expect(_lecturasDeLaLista(cliente), 1);
  });

  testWidgets('un alta nueva después de un aviso lo quita', (tester) async {
    // Arrange
    await _montar(tester);
    await _darDeAlta(tester, 'otra.empresa@ejemplo.edu');

    // Act
    await _darDeAlta(tester, 'nueva@ejemplo.edu');

    // Assert
    expect(find.byType(MaatBanner), findsNothing);
  });

  testWidgets('inactivar desde la fila pide confirmarlo, lo manda por POST y '
      'vuelve a pedir la lista', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(
      tester,
      find.byTooltip('Inactivar el acceso de $_responsable'),
    );

    // Act
    await _tocar(tester, find.text('Inactivar'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(
      (enviado.metodo, enviado.ruta),
      ('POST', '$_empresa/usuarios/usr-responsable/inactivar'),
    );
    expect(_lecturasDeLaLista(cliente), 2);
  });

  testWidgets('si la API no deja inactivar, su mensaje se lee en el diálogo '
      'y la lista no se vuelve a pedir', (tester) async {
    // Arrange
    const mensaje =
        'Es el último que administra los usuarios de esta empresa: dale el '
        'permiso a otro antes';
    final cliente = await _montar(
      tester,
      otras: {
        '$_empresa/usuarios/usr-analista/inactivar': const ErrorDeApi(
          409,
          mensaje,
        ),
      },
    );
    await _tocar(
      tester,
      find.byTooltip('Inactivar el acceso de analista@ejemplo.edu'),
    );

    // Act
    await _tocar(tester, find.text('Inactivar'));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(_lecturasDeLaLista(cliente), 1);
  });

  testWidgets('un acceso inactivo ofrece reactivarlo, no inactivarlo', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, usuarios: [_usuario(_inactivo, activo: false)]);

    // Assert
    expect(find.byTooltip('Inactivar el acceso de $_inactivo'), findsNothing);
    expect(find.byTooltip('Reactivar el acceso de $_inactivo'), findsOneWidget);
  });

  testWidgets('reactivar desde la fila pide confirmarlo, lo manda por POST y '
      'vuelve a pedir la lista', (tester) async {
    // Arrange
    final cliente = await _montar(
      tester,
      usuarios: [_usuario(_inactivo, activo: false)],
      otras: {'$_empresa/usuarios/usr-$_inactivo/reactivar': null},
    );
    await _tocar(tester, find.byTooltip('Reactivar el acceso de $_inactivo'));
    expect(find.text('¿Reactivar el acceso de $_inactivo?'), findsOneWidget);
    expect(
      find.text(
        'Vuelve a entrar a esta empresa con el rol y las áreas que tenía.',
      ),
      findsOneWidget,
    );

    // Act
    await _tocar(tester, find.text('Reactivar'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(
      (enviado.metodo, enviado.ruta),
      ('POST', '$_empresa/usuarios/usr-$_inactivo/reactivar'),
    );
    expect(_lecturasDeLaLista(cliente), 2);
  });

  testWidgets('sin usuarios.editar, muestra el candado y no llama a la API', (
    tester,
  ) async {
    // Arrange y Act
    final cliente = await _montar(
      tester,
      permisos: {...permisosDelAnalista}..remove('usuarios.editar'),
    );

    // Assert
    expect(find.text('No tienes acceso a los usuarios'), findsOneWidget);
    expect(cliente.leidas, isEmpty);
  });

  testWidgets('si la API falla, muestra su mensaje y ofrece reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      usuarios: const ErrorDeApi(404, 'No existe la empresa emp-demo'),
    );

    // Assert
    expect(find.text('No se pudieron cargar los usuarios'), findsOneWidget);
    expect(find.text('No existe la empresa emp-demo'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Reintentar'), findsOneWidget);
  });

  testWidgets('reintentar vuelve a pedir los usuarios', (tester) async {
    // Arrange
    final cliente = await _montar(
      tester,
      usuarios: const ErrorDeApi(500, 'Falló la base'),
    );

    // Act
    await tester.tap(find.widgetWithText(OutlinedButton, 'Reintentar'));
    await tester.pumpAndSettle();

    // Assert
    expect(_lecturasDeLaLista(cliente), 2);
  });
}
