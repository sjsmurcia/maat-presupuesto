import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/pantalla_tablero.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas.dart';

const _sinAprobar =
    'El presupuesto de 2026 no está aprobado: el tablero se ve desde que se '
    'aprueba';

Future<ClienteHttpFalso> _abrir(
  WidgetTester tester,
  Map<String, Object?> respuestas, {
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaTablero(),
    respuestas: respuestas,
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

/// Octubre del ejemplo, con Tecnología y sus dos cuentas.
final Json _octubre = ejemplosTablero[rutaDelMes(10)]! as Json;
final Json _tecnologia = (_octubre['areas']! as List<Object?>).single! as Json;

/// Administración, con solo la primera cuenta de Tecnología (5101).
final Json _administracion = {
  ..._tecnologia,
  'area_id': 'adm',
  'nombre': 'Administración',
  'cuentas': [(_tecnologia['cuentas']! as List<Object?>).first],
};

Json _conLasDos(int mes, {bool cerrado = false}) =>
    tablero(mes, [_tecnologia, _administracion], cerrado: cerrado);

Future<void> _elegir(WidgetTester tester, Finder filtro, String opcion) async {
  await tester.tap(filtro);
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

final Finder _filtroDeArea = find.byType(DropdownButton<String>);
final Finder _filtroDeMes = find.byType(DropdownButton<int>);

void main() {
  testWidgets('el tablero abre en el mes abierto con la primera área', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, ejemplosTablero);

    // Assert
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
    expect(find.text('5204 Servicios en la nube'), findsOneWidget);
    expect(find.text('Total de gastos'), findsOneWidget);
    expect(find.textContaining('Octubre está abierto'), findsOneWidget);
  });

  testWidgets('sin tablero.ver muestra que no tiene acceso y no pide el '
      'tablero (D52)', (tester) async {
    // Arrange
    final sinPermiso = empresaCon(permisos: {'presupuesto.ver'});

    // Act
    final cliente = await _abrir(tester, ejemplosTablero, empresa: sinPermiso);

    // Assert
    expect(find.text('No tienes acceso al tablero'), findsOneWidget);
    expect(cliente.leidas, isEmpty);
  });

  testWidgets('sin el presupuesto aprobado muestra el mensaje de la API '
      '(D108)', (tester) async {
    // Arrange y Act
    await _abrir(tester, {
      rutaDelMes(10): const ErrorDeApi(409, _sinAprobar),
    });

    // Assert
    expect(find.text(_sinAprobar), findsOneWidget);
  });

  testWidgets('sin áreas que comparar muestra el vacío', (tester) async {
    // Arrange y Act
    await _abrir(tester, {rutaDelMes(10): tablero(10, [])});

    // Assert
    expect(
      find.text('Tus áreas no tienen nada que comparar en 2026'),
      findsOneWidget,
    );
  });

  testWidgets('un área sin nada propio muestra el vacío con su nombre', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, {
      rutaDelMes(10): tablero(10, [area('com', 'Comercial')]),
    });

    // Assert
    expect(
      find.text('Comercial no tiene nada propio que comparar en 2026'),
      findsOneWidget,
    );
  });

  testWidgets('la cabecera elige el área y el mes, con los meses de enero '
      'al abierto', (tester) async {
    // Arrange
    await _abrir(tester, ejemplosTablero);

    // Act
    await tester.tap(_filtroDeMes);
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('ÁREA'), findsOneWidget);
    expect(find.text('Tecnología'), findsOneWidget);
    expect(find.text('Enero 2026'), findsOneWidget);
    expect(find.text('Noviembre 2026'), findsNothing);
  });

  testWidgets('elegir otra área muestra lo suyo sin pedir el tablero de '
      'nuevo', (tester) async {
    // Arrange
    final cliente = await _abrir(tester, {rutaDelMes(10): _conLasDos(10)});

    // Act
    await _elegir(tester, _filtroDeArea, 'Administración');

    // Assert
    expect(find.text('5101 Sueldos y salarios'), findsOneWidget);
    expect(find.text('5204 Servicios en la nube'), findsNothing);
    expect(cliente.leidas, [rutaDelMes(10)]);
  });

  testWidgets('elegir otro mes pide su tablero y sigue en el área elegida', (
    tester,
  ) async {
    // Arrange
    final cliente = await _abrir(tester, {
      rutaDelMes(10): _conLasDos(10),
      rutaDelMes(9): _conLasDos(9, cerrado: true),
    });
    await _elegir(tester, _filtroDeArea, 'Administración');

    // Act
    await _elegir(tester, _filtroDeMes, 'Septiembre 2026');

    // Assert
    expect(find.text('SEPTIEMBRE 2026 · CERRADO'), findsOneWidget);
    expect(find.text('5204 Servicios en la nube'), findsNothing);
    expect(cliente.leidas, [rutaDelMes(10), rutaDelMes(9)]);
  });

  testWidgets('un área con avisos los muestra al pie de su tabla (D110)', (
    tester,
  ) async {
    // Arrange
    final conAviso = {
      ..._tecnologia,
      'avisos': [aviso('CC-1920', '5204', 'BASE_SIN_VALORES')],
    };

    // Act
    await _abrir(tester, {
      rutaDelMes(10): tablero(10, [conAviso]),
    });

    // Assert
    expect(
      find.text(
        'CC-1920 · cuenta 5204 · La base de su regla no tiene valores este '
        'mes.',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('un área superior sin nada propio muestra su total con sus '
      'sub-áreas (D109)', (tester) async {
    // Arrange
    final totales = (_tecnologia['totales']! as List<Object?>).cast<Json>();

    // Act
    await _abrir(tester, {
      rutaDelMes(10): tablero(10, [
        area('com', 'Comercial', conSubAreas: totales),
      ]),
    });

    // Assert
    expect(find.text('Total de gastos con sub-áreas'), findsOneWidget);
    expect(find.textContaining('no tiene nada propio'), findsNothing);
  });
}
