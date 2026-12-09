import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejemplos_reportes.dart';
import 'package:maat_presupuesto/features/reportes/datos/reportes_api.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/pantalla_reportes.dart';

import '../../../core/montar_pantalla.dart';

typedef Json = Map<String, Object?>;

String _ruta({int mes = 10, String? areaId}) => rutaDeLaEjecucion((
  empresa: 'emp-demo',
  anio: 2026,
  mes: mes,
  areaId: areaId,
));

/// Tecnología en octubre, el ejemplo de la demo, con sus gastos.
final Json _octubre = ejemplosReportes[_ruta()]! as Json;
final Json _gastos =
    (_octubre['naturalezas']! as List<Object?>).single! as Json;

/// Ventas, con un bloque de ingresos antes que el de gastos (D107).
final Json _ventas = {
  ..._octubre,
  'areas': [
    ...(_octubre['areas']! as List<Object?>),
    {'area_id': 'ven', 'codigo': 'VEN', 'nombre': 'Ventas'},
  ],
  'area_id': 'ven',
  'naturalezas': [
    {..._gastos, 'naturaleza': 'INGRESO', 'total': _totalDeIngresos},
    _gastos,
  ],
};

final Json _totalDeIngresos = {
  ...(_gastos['total']! as Json),
  'acumulado': {
    ...((_gastos['total']! as Json)['acumulado']! as Json),
    'real': '1300000.00',
  },
};

Future<ClienteHttpFalso> _abrir(
  WidgetTester tester,
  Map<String, Object?> respuestas, {
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaReportes(),
    respuestas: respuestas,
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Future<void> _elegir(WidgetTester tester, Finder filtro, String opcion) async {
  await tester.tap(filtro);
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

final Finder _filtroDeMes = find.byType(DropdownButton<int>);
Finder get _filtroDeArea => find.byType(DropdownButton<String>).first;
Finder get _filtroDeNaturaleza => find.byType(DropdownButton<String>).last;

void main() {
  testWidgets('los reportes abren en el mes abierto con el acumulado de la '
      'primera área', (tester) async {
    // Arrange y Act
    await _abrir(tester, ejemplosReportes);

    // Assert
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
    expect(find.text('ACUMULADO DE ENERO A OCTUBRE'), findsOneWidget);
    expect(find.text('1,280,000.00'), findsOneWidget);
    expect(find.text('1,249,900.00'), findsOneWidget);
    expect(find.text('(30,100.00)'), findsOneWidget);
  });

  testWidgets('sin reportes.ver muestra que no tiene acceso y no pide el '
      'reporte (D136)', (tester) async {
    // Arrange
    final sinPermiso = empresaCon(permisos: {'tablero.ver'});

    // Act
    final cliente = await _abrir(tester, ejemplosReportes, empresa: sinPermiso);

    // Assert
    expect(find.text('No tienes acceso a los reportes'), findsOneWidget);
    expect(cliente.leidas, isEmpty);
  });

  testWidgets('sin nada que comparar muestra el estado vacío', (tester) async {
    // Arrange
    final vacio = {
      ..._octubre,
      'areas': <Object?>[],
      'area_id': null,
      'naturalezas': <Object?>[],
    };

    // Act
    await _abrir(tester, {_ruta(): vacio});

    // Assert
    expect(
      find.text('Tus áreas no tienen nada que comparar en 2026'),
      findsOneWidget,
    );
  });

  testWidgets('elegir otra área pide su reporte', (tester) async {
    // Arrange
    final cliente = await _abrir(tester, {
      _ruta(): _ventas,
      _ruta(areaId: _idTecnologia): _octubre,
    });

    // Act
    await _elegir(tester, _filtroDeArea, 'Tecnología');

    // Assert
    expect(cliente.leidas.last, _ruta(areaId: _idTecnologia));
  });

  testWidgets('elegir otro mes pide el reporte de ese mes', (tester) async {
    // Arrange
    final cliente = await _abrir(tester, {
      ...ejemplosReportes,
      _ruta(mes: 9): {..._octubre, 'mes': 9, 'cerrado': true},
    });

    // Act
    await _elegir(tester, _filtroDeMes, 'Septiembre 2026');

    // Assert
    expect(cliente.leidas.last, _ruta(mes: 9));
    expect(find.text('SEPTIEMBRE 2026 · CERRADO'), findsOneWidget);
  });

  testWidgets('abre en la primera naturaleza, y elegir otra la muestra sin '
      'pedir nada', (tester) async {
    // Arrange
    final cliente = await _abrir(tester, {_ruta(): _ventas});
    expect(find.text('1,300,000.00'), findsOneWidget);

    // Act
    await _elegir(tester, _filtroDeNaturaleza, 'Gastos');

    // Assert
    expect(find.text('1,249,900.00'), findsOneWidget);
    expect(cliente.leidas, [_ruta()]);
  });
}

const _idTecnologia = 'a0000000-0000-0000-0000-000000000003';
