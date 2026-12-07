import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario_nuevo.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/dialogo_de_alta.dart';

import '../../../core/widgets/montar.dart';

const _verbo = 'Dar de alta';
const _ventas = 'a0000000-0000-0000-0000-000000000005';
const _inicial = 'dieciseis-letras';

final List<Rol> _roles = [
  for (final json in ejemplosUsuarios['/empresas/emp-demo/roles']! as List)
    Rol.desdeJson(json as Map<String, Object?>),
];
final List<AreaElegible> _areas = [
  for (final json in areasDemo) AreaElegible.desdeJson(json),
];

/// Abre el diálogo con [darDeAlta] y devuelve lo que da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  DarDeAlta? darDeAlta,
}) async {
  late Future<bool> dadoDeAlta;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => dadoDeAlta = darDeAltaConDialogo(
          context,
          roles: _roles,
          areas: _areas,
          darDeAlta: darDeAlta ?? (_) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return dadoDeAlta;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Finder _campo(String rotulo) => find.descendant(
  of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
  matching: find.byType(TextField),
);

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  await tester.enterText(_campo(rotulo), texto);
  await tester.pump();
}

/// Abre la lista del rol y elige [nombre]. Toca la lista y no su texto,
/// porque la pista no recibe el toque.
Future<void> _elegirRol(WidgetTester tester, String nombre) async {
  await _tocar(tester, find.byType(DropdownButton<String>));
  await _tocar(tester, find.text(nombre).last);
}

/// Llena lo que el alta pide: correo, contraseña y [rol].
Future<void> _llenar(WidgetTester tester, {required String rol}) async {
  await _escribir(tester, 'Correo', ' nueva@ejemplo.edu ');
  await _escribir(tester, 'Contraseña inicial', _inicial);
  await _elegirRol(tester, rol);
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  for (final (caso, email, password, rol, opacidad) in [
    ('sin correo', '  ', _inicial, 'Analista de presupuesto', 0.45),
    (
      'sin contraseña',
      'nueva@ejemplo.edu',
      '',
      'Analista de presupuesto',
      0.45,
    ),
    ('sin rol', 'nueva@ejemplo.edu', _inicial, null, 0.45),
    (
      'con correo, contraseña y rol',
      'x@ejemplo.edu',
      _inicial,
      'Analista de presupuesto',
      1.0,
    ),
  ]) {
    testWidgets('$caso, el verbo se ve a $opacidad', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _escribir(tester, 'Correo', email);
      await _escribir(tester, 'Contraseña inicial', password);
      if (rol != null) await _elegirRol(tester, rol);

      // Assert
      expect(_opacidadDelVerbo(tester), opacidad);
    });
  }

  testWidgets('la contraseña inicial no se ve al escribirla', (tester) async {
    // Arrange
    await _abrir(tester);

    // Act
    await _escribir(tester, 'Contraseña inicial', _inicial);

    // Assert
    expect(
      tester.widget<TextField>(_campo('Contraseña inicial')).obscureText,
      isTrue,
    );
    expect(tester.widget<TextField>(_campo('Correo')).obscureText, isFalse);
  });

  testWidgets('avisa que un correo de otra empresa sigue con su contraseña', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    expect(
      find.text(
        'Si el correo ya entra a otra empresa, recibe solo el acceso a esta: '
        'sigue con su contraseña y la inicial no se usa.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('con un analista manda el correo sin espacios, la contraseña '
      'y el rol sin áreas, cierra y da true', (tester) async {
    // Arrange
    final altas = <Map<String, Object?>>[];
    final dadoDeAlta = await _abrir(
      tester,
      darDeAlta: (usuario) async => altas.add(usuario.aJson()),
    );
    await _llenar(tester, rol: 'Analista de presupuesto');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(altas, [
      {
        'email': 'nueva@ejemplo.edu',
        'password': _inicial,
        'rol_id': 'rol-analista',
        'areas': <String>[],
      },
    ]);
    expect(await dadoDeAlta, isTrue);
  });

  testWidgets('con un responsable manda las áreas marcadas', (tester) async {
    // Arrange
    final altas = <UsuarioNuevo>[];
    await _abrir(tester, darDeAlta: (usuario) async => altas.add(usuario));
    await _llenar(tester, rol: 'Responsable de área');
    await _tocar(tester, find.widgetWithText(CheckboxListTile, 'VTA · Ventas'));

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(altas.single.rolId, 'rol-responsable');
    expect(altas.single.areas, [_ventas]);
  });

  testWidgets('pasar de responsable a analista manda el alta sin las áreas '
      'marcadas', (tester) async {
    // Arrange
    final altas = <UsuarioNuevo>[];
    await _abrir(tester, darDeAlta: (usuario) async => altas.add(usuario));
    await _llenar(tester, rol: 'Responsable de área');
    await _tocar(tester, find.widgetWithText(CheckboxListTile, 'VTA · Ventas'));
    await _elegirRol(tester, 'Analista de presupuesto');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(altas.single.rolId, 'rol-analista');
    expect(altas.single.areas, isEmpty);
  });

  testWidgets('con «Cancelar» no manda nada y da false', (tester) async {
    // Arrange
    final altas = <UsuarioNuevo>[];
    final dadoDeAlta = await _abrir(
      tester,
      darDeAlta: (usuario) async => altas.add(usuario),
    );
    await _llenar(tester, rol: 'Analista de presupuesto');

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(altas, isEmpty);
    expect(await dadoDeAlta, isFalse);
  });

  testWidgets('si la API lo rechaza, su mensaje se lee en el diálogo y lo '
      'escrito se queda', (tester) async {
    // Arrange
    const mensaje = 'La contraseña inicial necesita 16 caracteres o más.';
    await _abrir(
      tester,
      darDeAlta: (_) async => throw const ErrorDeApi(422, mensaje),
    );
    await _llenar(tester, rol: 'Analista de presupuesto');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(
      tester.widget<TextField>(_campo('Correo')).controller!.text,
      ' nueva@ejemplo.edu ',
    );
  });
}
