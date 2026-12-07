import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/campos_de_rol_y_areas.dart';

import '../../../core/widgets/montar.dart';

Rol _rol(String id, {required bool porAreas}) => Rol(
  id: id,
  codigo: id,
  nombre: id,
  esSistema: true,
  porAreas: porAreas,
  permisos: const {},
);

final List<Rol> _roles = [
  _rol('analista', porAreas: false),
  _rol('responsable', porAreas: true),
];

void main() {
  for (final (rolId, areas) in [
    ('responsable', ['a-1']),
    ('analista', <String>[]),
    (null, <String>[]),
  ]) {
    test('areasQueVan con el rol $rolId da $areas', () {
      // Act
      final van = areasQueVan(_roles, rolId, {'a-1'});

      // Assert
      expect(van, areas);
    });
  }

  testWidgets('sin rol elegido, pide el rol y no dice nada de las áreas', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      CamposDeRolYAreas(
        roles: _roles,
        areas: const [],
        rolId: null,
        marcadas: const {},
        alElegirRol: (_) {},
        alMarcar: (_, {required marcada}) {},
      ),
    );

    // Assert
    expect(find.text('Elige su rol'), findsOneWidget);
    expect(find.text('Este rol ve todas las áreas.'), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
  });
}
