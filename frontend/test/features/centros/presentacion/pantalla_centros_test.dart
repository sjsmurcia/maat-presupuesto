import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const TokensMaat _t = TokensMaat.claro;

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
}
