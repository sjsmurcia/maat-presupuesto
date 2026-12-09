import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/explicacion_de_permisos.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/pantalla_roles.dart';

import '../../../core/montar_pantalla.dart';

const _empresa = '/empresas/emp-demo';
const _administrador = 'Administrador';
const _analista = 'Analista de presupuesto';
const _responsable = 'Responsable de área';
const _porAreas = 'Ve solo las áreas de su acceso';

/// Los nombres de los permisos de la demo, en el orden de la API.
final List<String> _permisos = [
  for (final permiso
      in ejemplosUsuarios['$_empresa/permisos']! as List<Object?>)
    (permiso! as Map<String, Object?>)['nombre']! as String,
];

/// Un rol propio de la empresa, para ver su lápiz junto a los del sistema.
const Map<String, Object?> _auditor = {
  'id': 'rol-auditor',
  'codigo': 'auditor',
  'nombre': 'Auditor',
  'es_sistema': false,
  'por_areas': false,
  'permisos': ['tablero.ver'],
};

/// Los roles de la demo y el [_auditor]; su PATCH responde vacío.
final Map<String, Object?> _conElAuditor = {
  '$_empresa/roles': [
    ...ejemplosUsuarios['$_empresa/roles']! as List<Object?>,
    _auditor,
  ],
  '$_empresa/roles/rol-auditor': null,
};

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

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Finder _casillaDelDialogo(String texto) =>
    find.widgetWithText(CheckboxListTile, texto);

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  await tester.enterText(
    find.descendant(
      of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
      matching: find.byType(TextField),
    ),
    texto,
  );
  await tester.pump();
}

void main() {
  testWidgets('con los ejemplos, el administrador lleva los doce permisos', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(_marcados(tester, _administrador), _permisos);
  });

  testWidgets('con los ejemplos, el analista lleva todos menos crear '
      'empresas', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: crear empresas es solo del Administrador (D135)
    expect(
      _marcados(tester, _analista),
      _permisos.where((permiso) => permiso != 'Crear empresas'),
    );
  });

  testWidgets('con los ejemplos, el responsable solo ve el presupuesto, los '
      'reportes y el tablero', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(_marcados(tester, _responsable), [
      'Ver el presupuesto',
      'Ver los reportes',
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

  testWidgets('cada permiso dice qué deja hacer', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    for (final explicacion in explicacionDelPermiso.values) {
      expect(find.text(explicacion), findsOneWidget);
    }
  });

  testWidgets('la fila de las áreas dice qué limita', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(
      find.text(
        'Lo que dejan ver sus permisos, solo de sus áreas y sub-áreas; sin '
        'marcar, ve todas.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('un permiso sin explicación se ve sin ella', (tester) async {
    // Arrange y Act
    await _montar(
      tester,
      otras: {
        '$_empresa/permisos': [
          {'codigo': 'nuevo.permiso', 'nombre': 'Un permiso nuevo'},
        ],
      },
    );

    // Assert
    expect(find.text('Un permiso nuevo'), findsOneWidget);
    expect(find.text('nuevo.permiso'), findsOneWidget);
  });

  testWidgets('la cabecera dice cuántos roles hay', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('3 roles'), findsOneWidget);
  });

  testWidgets('las casillas solo se leen', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    final casillas = tester.widgetList<Checkbox>(find.byType(Checkbox));
    expect(casillas, hasLength(39));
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

  testWidgets('«Nuevo rol» lo manda por POST con lo elegido y vuelve a pedir '
      'los roles', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Nuevo rol'));
    await _escribir(tester, 'Código', 'auditor');
    await _escribir(tester, 'Nombre', 'Auditor');
    await _tocar(tester, _casillaDelDialogo('Ver el tablero'));

    // Act
    await _tocar(tester, find.text('Crear el rol'));

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '$_empresa/roles'));
    expect(enviado.cuerpo, {
      'codigo': 'auditor',
      'nombre': 'Auditor',
      'por_areas': false,
      'permisos': ['tablero.ver'],
    });
    expect(_lecturas(cliente, 'roles'), 2);
  });

  for (final (dialogo, boton) in [
    ('del rol nuevo', find.text('Nuevo rol')),
    ('de editar', find.byTooltip('Editar el rol Auditor')),
  ]) {
    testWidgets('con «Cancelar» en el diálogo $dialogo, los roles no se '
        'vuelven a pedir', (tester) async {
      // Arrange
      final cliente = await _montar(tester, otras: _conElAuditor);
      await _tocar(tester, boton);

      // Act
      await _tocar(tester, find.text('Cancelar'));

      // Assert
      expect(cliente.enviados, isEmpty);
      expect(_lecturas(cliente, 'roles'), 1);
    });
  }

  testWidgets('si los roles no cargan, «Nuevo rol» se ve atenuado', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      otras: {'$_empresa/roles': const ErrorDeApi(500, 'Falló la base')},
    );

    // Assert
    final boton = find.ancestor(
      of: find.text('Nuevo rol'),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(boton).opacity, 0.45);
  });

  testWidgets('sin usuarios.editar, no ofrece crear un rol', (tester) async {
    // Arrange y Act
    await _montar(
      tester,
      permisos: {...permisosDelAnalista}..remove('usuarios.editar'),
    );

    // Assert
    expect(find.text('Nuevo rol'), findsNothing);
  });

  testWidgets('un rol propio lleva el lápiz y los del sistema no', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, otras: _conElAuditor);

    // Assert
    expect(find.byTooltip('Editar el rol Auditor'), findsOneWidget);
    expect(find.byTooltip('Editar el rol $_analista'), findsNothing);
    expect(find.byTooltip('Editar el rol $_responsable'), findsNothing);
  });

  testWidgets('editar un rol propio lo manda por PATCH y vuelve a pedir los '
      'roles', (tester) async {
    // Arrange
    final cliente = await _montar(tester, otras: _conElAuditor);
    await _tocar(tester, find.byTooltip('Editar el rol Auditor'));
    await _tocar(tester, _casillaDelDialogo('Ver el presupuesto'));

    // Act
    await _tocar(tester, find.text('Guardar el rol'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(
      (enviado.metodo, enviado.ruta),
      (
        'PATCH',
        '$_empresa/roles/rol-auditor',
      ),
    );
    expect(enviado.cuerpo, {
      'nombre': 'Auditor',
      'por_areas': false,
      'permisos': ['presupuesto.ver', 'tablero.ver'],
    });
    expect(_lecturas(cliente, 'roles'), 2);
  });
}
