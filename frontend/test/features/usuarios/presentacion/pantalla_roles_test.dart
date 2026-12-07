import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/pantalla_roles.dart';

import '../../../core/montar_pantalla.dart';

const _empresa = '/empresas/emp-demo';
const _analista = 'Analista de presupuesto';
const _responsable = 'Responsable de área';
const _porAreas = 'Ve solo las áreas de su acceso';

/// Los nombres de los permisos de la demo, en el orden de la API.
final List<String> _permisos = [
  for (final permiso
      in ejemplosUsuarios['$_empresa/permisos']! as List<Object?>)
    (permiso! as Map<String, Object?>)['nombre']! as String,
];

Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  Set<String> permisos = permisosDelAnalista,
  Map<String, Object?> otras = const {},
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaRoles(),
    empresa: empresaCon(permisos: permisos),
    respuestas: {...ejemplosUsuarios, ...otras},
  );
  await tester.pumpAndSettle();
  return cliente;
}

/// La casilla del [renglon] en la columna del [rol].
Checkbox _casilla(WidgetTester tester, String rol, String renglon) =>
    tester.widget<Checkbox>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Checkbox && widget.semanticLabel == '$rol: $renglon',
      ),
    );

List<String> _marcados(WidgetTester tester, String rol) => [
  for (final permiso in _permisos)
    if (_casilla(tester, rol, permiso).value ?? false) permiso,
];

int _lecturas(ClienteHttpFalso cliente, String ruta) =>
    cliente.leidas.where((leida) => leida == '$_empresa/$ruta').length;

void main() {
  testWidgets('con los ejemplos, el analista lleva los diez permisos', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(_marcados(tester, _analista), _permisos);
  });

  testWidgets('con los ejemplos, el responsable solo ve el presupuesto y el '
      'tablero', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(_marcados(tester, _responsable), [
      'Ver el presupuesto',
      'Ver el tablero',
    ]);
  });

  for (final (rol, esPorAreas) in [(_analista, false), (_responsable, true)]) {
    testWidgets('la fila de las áreas de $rol va marcada: $esPorAreas', (
      tester,
    ) async {
      // Arrange y Act
      await _montar(tester);

      // Assert
      expect(_casilla(tester, rol, _porAreas).value, esPorAreas);
    });
  }

  testWidgets('cada rol es una columna y cada permiso dice su código', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('ANALISTA DE PRESUPUESTO'), findsOneWidget);
    expect(find.text('RESPONSABLE DE ÁREA'), findsOneWidget);
    expect(find.text('Administrar los usuarios y sus roles'), findsOneWidget);
    expect(find.text('usuarios.editar'), findsOneWidget);
  });

  testWidgets('la cabecera dice cuántos roles hay', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('2 roles'), findsOneWidget);
  });

  testWidgets('las casillas solo se leen', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    final casillas = tester.widgetList<Checkbox>(find.byType(Checkbox));
    expect(casillas, hasLength(22));
    expect(casillas.where((casilla) => casilla.onChanged != null), isEmpty);
  });

  testWidgets('con roles del sistema, dice que no se editan', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('Los roles del sistema no se editan.'), findsOneWidget);
  });

  testWidgets('sin roles del sistema, no dice que no se editan', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      otras: {
        '$_empresa/roles': [
          {
            'id': 'rol-propio',
            'codigo': 'propio',
            'nombre': 'Propio',
            'es_sistema': false,
            'por_areas': false,
            'permisos': ['tablero.ver'],
          },
        ],
      },
    );

    // Assert
    expect(find.text('1 rol'), findsOneWidget);
    expect(find.text('Los roles del sistema no se editan.'), findsNothing);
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
    expect(find.text('No tienes acceso a los roles'), findsOneWidget);
    expect(cliente.leidas, isEmpty);
  });

  testWidgets('si la API falla, muestra su mensaje y ofrece reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      otras: {'$_empresa/permisos': const ErrorDeApi(500, 'Falló la base')},
    );

    // Assert
    expect(find.text('No se pudieron cargar los roles'), findsOneWidget);
    expect(find.text('Falló la base'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Reintentar'), findsOneWidget);
  });

  testWidgets('reintentar vuelve a pedir los roles', (tester) async {
    // Arrange
    final cliente = await _montar(
      tester,
      otras: {'$_empresa/roles': const ErrorDeApi(500, 'Falló la base')},
    );

    // Act
    await tester.tap(find.widgetWithText(OutlinedButton, 'Reintentar'));
    await tester.pumpAndSettle();

    // Assert
    expect(_lecturas(cliente, 'roles'), 2);
  });
}
