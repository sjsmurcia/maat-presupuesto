import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/campos_del_ajuste.dart';

const _lineas = {
  'lin-4': '5101 · Sueldos y salarios · Tecnología',
  'lin-8': '5204 · Nube y correo compartidos · Tecnología',
};

Future<void> _montar(WidgetTester tester, Widget campos) {
  tester.view
    ..physicalSize = const Size(1440, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      home: Scaffold(body: SizedBox(width: 600, child: campos)),
    ),
  );
}

/// Monta el lado de donde sale, en octubre y sin línea, y devuelve lo que
/// avisa al cambiar.
Future<List<LineaYMes>> _montarLado(WidgetTester tester) async {
  final avisos = <LineaYMes>[];
  await _montar(
    tester,
    CamposDelLado(
      rotulo: 'Desde la línea',
      lado: (linea: null, mes: 10),
      lineas: _lineas,
      alCambiar: avisos.add,
    ),
  );
  return avisos;
}

/// Abre la lista que muestra [lista] y elige [opcion]. Toca la lista y no
/// su texto, porque una pista no recibe el toque.
Future<void> _elegir(WidgetTester tester, String lista, String opcion) async {
  final desplegable = find.ancestor(
    of: find.text(lista),
    matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
  );
  await tester.tap(desplegable);
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('TiposDeAjuste muestra los tres tipos y lo que hace el '
      'elegido', (tester) async {
    // Arrange y Act
    await _montar(tester, TiposDeAjuste('AUMENTO', alElegir: (_) {}));

    // Assert
    expect(find.text('Traslado'), findsOneWidget);
    expect(find.text('Aumento'), findsOneWidget);
    expect(find.text('Rebaja'), findsOneWidget);
    expect(
      find.text('Un aumento sube una línea en un mes y sube el total del año.'),
      findsOneWidget,
    );
  });

  testWidgets('TiposDeAjuste al tocar otro tipo avisa su código', (
    tester,
  ) async {
    // Arrange
    String? elegido;
    await _montar(
      tester,
      TiposDeAjuste('TRASLADO', alElegir: (tipo) => elegido = tipo),
    );

    // Act
    await tester.tap(find.text('Rebaja'));
    await tester.pump();

    // Assert: el código que espera la API, no el nombre que se lee.
    expect(elegido, 'REBAJA');
  });

  testWidgets('CamposDelLado sin línea muestra su rótulo, la pista y su '
      'mes', (tester) async {
    // Arrange y Act
    await _montarLado(tester);

    // Assert
    expect(find.text('DESDE LA LÍNEA'), findsOneWidget);
    expect(find.text('Elige una línea'), findsOneWidget);
    expect(find.text('Octubre'), findsOneWidget);
  });

  testWidgets('CamposDelLado al elegir una línea la avisa con el mes que '
      'tenía', (tester) async {
    // Arrange
    final avisos = await _montarLado(tester);

    // Act
    await _elegir(tester, 'Elige una línea', _lineas['lin-8']!);

    // Assert
    expect(avisos, [(linea: 'lin-8', mes: 10)]);
  });

  testWidgets('CamposDelLado al elegir un mes lo avisa con la línea que '
      'tenía', (tester) async {
    // Arrange
    final avisos = await _montarLado(tester);

    // Act
    await _elegir(tester, 'Octubre', 'Diciembre');

    // Assert
    expect(avisos, [(linea: null, mes: 12)]);
  });

  testWidgets('MontoYMotivo deja escribir en el monto solo cifras, comas y '
      'puntos', (tester) async {
    // Arrange
    final monto = TextEditingController();
    addTearDown(monto.dispose);
    final motivo = TextEditingController();
    addTearDown(motivo.dispose);
    var cambios = 0;
    await _montar(
      tester,
      MontoYMotivo(monto: monto, motivo: motivo, alCambiar: () => cambios++),
    );

    // Act
    await tester.enterText(find.byType(TextField).first, 'L 18,500.00');

    // Assert
    expect(find.text('MONTO (L)'), findsOneWidget);
    expect(monto.text, '18,500.00');
    expect(cambios, 1);
  });
}
