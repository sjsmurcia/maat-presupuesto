import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/dialogo_del_rol.dart';

import '../../../core/widgets/montar.dart';

const _ventas = 'a0000000-0000-0000-0000-000000000005';
const _adm = 'a0000000-0000-0000-0000-000000000001';
const _veTodas = 'Este rol ve todas las áreas.';

List<Map<String, Object?>> _ejemplos(String ruta) =>
    (ejemplosUsuarios['/empresas/emp-demo/$ruta']! as List<Object?>)
        .cast<Map<String, Object?>>();

final List<Rol> _roles = [
  for (final json in _ejemplos('roles')) Rol.desdeJson(json),
];
final List<AreaElegible> _areas = [
  for (final json in areasDemo) AreaElegible.desdeJson(json),
];

/// El de la demo con ese correo: el responsable ve TI; el analista, todas.
Usuario _usuario(String email) => Usuario.desdeJson(
  _ejemplos('usuarios').firstWhere((json) => json['email'] == email),
);

typedef _Guardado = ({String rolId, List<String> areas});

/// Abre el diálogo de [email] con [guardar] y devuelve lo que da al
/// cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester,
  String email, {
  GuardarRol? guardar,
}) async {
  late Future<bool> guardado;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => guardado = cambiarRolConDialogo(
          context,
          usuario: _usuario(email),
          roles: _roles,
          areas: _areas,
          guardar: guardar ?? (_, _) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return guardado;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _elegirRol(WidgetTester tester, String nombre) async {
  await _tocar(tester, find.byType(DropdownButton<String>));
  await _tocar(tester, find.text(nombre).last);
}

Finder _casilla(String texto) => find.widgetWithText(CheckboxListTile, texto);

bool? _marcada(WidgetTester tester, String texto) =>
    tester.widget<CheckboxListTile>(_casilla(texto)).value;

void main() {
  testWidgets('con un responsable, abre con su rol y su área marcada', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, 'responsable@ejemplo.edu');

    // Assert
    expect(find.text('responsable@ejemplo.edu'), findsOneWidget);
    expect(find.text('Responsable de área'), findsOneWidget);
    expect(_marcada(tester, 'TI · Tecnología'), isTrue);
    expect(_marcada(tester, 'ADM · Administración'), isFalse);
    expect(find.byType(CheckboxListTile), findsNWidgets(5));
  });

  testWidgets('con un analista, no pide áreas: dice que ve todas', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, 'analista@ejemplo.edu');

    // Assert
    expect(find.text('Analista de presupuesto'), findsOneWidget);
    expect(find.text(_veTodas), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('pasar a responsable pide las áreas y manda las marcadas, '
      'cierra y da true', (tester) async {
    // Arrange
    final guardados = <_Guardado>[];
    final guardado = await _abrir(
      tester,
      'analista@ejemplo.edu',
      guardar: (rolId, areas) async =>
          guardados.add((rolId: rolId, areas: areas)),
    );
    await _elegirRol(tester, 'Responsable de área');
    await _tocar(tester, _casilla('VTA · Ventas'));
    await _tocar(tester, _casilla('ADM · Administración'));

    // Act
    await _tocar(tester, find.text('Guardar'));

    // Assert
    expect(guardados.single.rolId, 'rol-responsable');
    expect(guardados.single.areas, [_ventas, _adm]);
    expect(await guardado, isTrue);
  });

  testWidgets('desmarcar un área la quita de las que manda', (tester) async {
    // Arrange
    final guardados = <_Guardado>[];
    await _abrir(
      tester,
      'responsable@ejemplo.edu',
      guardar: (rolId, areas) async =>
          guardados.add((rolId: rolId, areas: areas)),
    );
    await _tocar(tester, _casilla('VTA · Ventas'));
    await _tocar(tester, _casilla('TI · Tecnología'));

    // Act
    await _tocar(tester, find.text('Guardar'));

    // Assert
    expect(guardados.single.areas, [_ventas]);
  });

  testWidgets('pasar a analista manda el rol sin áreas, aunque tuviera', (
    tester,
  ) async {
    // Arrange
    final guardados = <_Guardado>[];
    await _abrir(
      tester,
      'responsable@ejemplo.edu',
      guardar: (rolId, areas) async =>
          guardados.add((rolId: rolId, areas: areas)),
    );
    await _elegirRol(tester, 'Analista de presupuesto');

    // Act
    await _tocar(tester, find.text('Guardar'));

    // Assert
    expect(guardados.single.rolId, 'rol-analista');
    expect(guardados.single.areas, isEmpty);
  });

  testWidgets('con «Cancelar» no manda nada y da false', (tester) async {
    // Arrange
    final guardados = <_Guardado>[];
    final guardado = await _abrir(
      tester,
      'responsable@ejemplo.edu',
      guardar: (rolId, areas) async =>
          guardados.add((rolId: rolId, areas: areas)),
    );
    await _tocar(tester, _casilla('VTA · Ventas'));

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(guardados, isEmpty);
    expect(await guardado, isFalse);
  });

  testWidgets('si la API lo rechaza, su mensaje se lee en el diálogo y lo '
      'marcado se queda', (tester) async {
    // Arrange
    const mensaje =
        'El rol Responsable de área es por áreas: elige al menos un área';
    await _abrir(
      tester,
      'responsable@ejemplo.edu',
      guardar: (_, _) async => throw const ErrorDeApi(422, mensaje),
    );
    await _tocar(tester, _casilla('TI · Tecnología'));
    await _tocar(tester, _casilla('VTA · Ventas'));

    // Act
    await _tocar(tester, find.text('Guardar'));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(_marcada(tester, 'VTA · Ventas'), isTrue);
  });
}
