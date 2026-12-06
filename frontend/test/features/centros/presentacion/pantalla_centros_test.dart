import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const TokensMaat _t = TokensMaat.claro;
const _rutaCentros = '/empresas/emp-demo/centros';
const _rutaAreas = '/empresas/emp-demo/areas';

/// Los ejemplos con un centro o un área inactivos: la semilla no trae
/// ninguno.
Map<String, Object?> _inactivar(String ruta, String codigo, String campo) => {
  ...ejemplosCentros,
  ruta: [
    for (final fila
        in (ejemplosCentros[ruta]! as List<Object?>)
            .cast<Map<String, Object?>>())
      {...fila, if (fila['codigo'] == codigo) campo: false},
  ],
};

Finder _chipsDe(EstadoChip estado) => find.byWidgetPredicate(
  (widget) => widget is MaatChip && widget.estado == estado,
);

Future<void> _irAAreas(WidgetTester tester) async {
  await tester.tap(find.text('Áreas'));
  await tester.pumpAndSettle();
}

Future<void> _montar(
  WidgetTester tester, [
  Map<String, Object?> respuestas = ejemplosCentros,
]) async {
  await montarPantalla(tester, const PantallaCentros(), respuestas: respuestas);
  await tester.pumpAndSettle();
}

TextStyle _estilo(WidgetTester tester, String texto) =>
    tester.widget<Text>(find.text(texto).first).style!;

Color? _fondoDeLaFila(WidgetTester tester, String codigo) {
  final fila = find.ancestor(
    of: find.text(codigo),
    matching: find.byWidgetPredicate(
      (widget) => widget is Container && widget.constraints != null,
    ),
  );
  return (tester.widget<Container>(fila.first).decoration! as BoxDecoration)
      .color;
}

void main() {
  testWidgets('con datos, el centro hijo va debajo de su superior y 16 más '
      'adentro', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: Contabilidad cuelga de Administración
    final superior = tester.getTopLeft(find.text('CC-1000'));
    final hijo = tester.getTopLeft(find.text('CC-1100'));
    expect(hijo.dx - superior.dx, 16);
    expect(hijo.dy, greaterThan(superior.dy));
    expect(find.text('NOMBRE DEL CENTRO'), findsOneWidget);
    expect(find.text('Nube compartida'), findsOneWidget);
  });

  testWidgets('con datos, la unidad de negocio va en chrome y 600', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: CC-1990 es de primer nivel y CC-1100, de segundo
    expect(_fondoDeLaFila(tester, 'CC-1990'), _t.chrome);
    expect(_estilo(tester, 'Gerencia general').fontWeight, FontWeight.w600);
    expect(_fondoDeLaFila(tester, 'CC-1100'), isNull);
    expect(_estilo(tester, 'Contabilidad').fontWeight, FontWeight.w400);
  });

  final tipos = {
    EstadoChip.especifico: 3,
    EstadoChip.generico: 2,
    EstadoChip.institucional: 1,
    EstadoChip.cebe: 1,
  };
  for (final MapEntry(key: estado, value: cuantos) in tipos.entries) {
    testWidgets('con datos, el tipo $estado va en su chip', (tester) async {
      // Arrange y Act
      await _montar(tester);

      // Assert
      expect(_chipsDe(estado), findsNWidgets(cuantos));
    });
  }

  testWidgets('con datos, el área responsable se ve por su nombre', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: la Nube compartida es de Tecnología
    final fila = find.ancestor(
      of: find.text('CC-1920'),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(of: fila.first, matching: find.text('Tecnología')),
      findsOneWidget,
    );
  });

  testWidgets('un centro inactivo lleva el chip INACTIVO', (tester) async {
    // Arrange y Act
    await _montar(tester, _inactivar(_rutaCentros, 'CC-1920', 'activo'));

    // Assert
    expect(find.text('INACTIVO'), findsOneWidget);
  });

  testWidgets('al pasar a Áreas, muestra el árbol de áreas y no los centros', (
    tester,
  ) async {
    // Arrange
    await _montar(tester);

    // Act
    await _irAAreas(tester);

    // Assert: Ventas es sub-área de Comercial
    final superior = tester.getTopLeft(find.text('Comercial'));
    final hija = tester.getTopLeft(find.text('Ventas'));
    expect(hija.dx - superior.dx, 16);
    expect(hija.dy, greaterThan(superior.dy));
    expect(find.text('ÁREA'), findsOneWidget);
    expect(find.text('CC-1000'), findsNothing);
  });

  testWidgets('un área inactiva lleva el chip INACTIVA', (tester) async {
    // Arrange
    await _montar(tester, _inactivar(_rutaAreas, 'VTA', 'activa'));

    // Act
    await _irAAreas(tester);

    // Assert
    expect(_chipsDe(EstadoChip.inactiva), findsOneWidget);
  });

  testWidgets('un fallo de la API muestra su mensaje y reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, {
      ...ejemplosCentros,
      _rutaCentros: const ErrorDeApi(404, 'No existe la empresa emp-demo'),
    });

    // Assert
    expect(find.text('No existe la empresa emp-demo'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });
}
