import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/pantalla_cuentas.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/cuentas';
const TokensMaat _t = TokensMaat.claro;

Future<void> _montar(WidgetTester tester, Object? respuesta) async {
  await montarPantalla(
    tester,
    const PantallaCuentas(),
    respuestas: {_ruta: respuesta},
  );
  await tester.pumpAndSettle();
}

TextStyle _estilo(WidgetTester tester, String texto) =>
    tester.widget<Text>(find.text(texto).first).style!;

Color? _fondoDeLaFila(WidgetTester tester, String texto) {
  final fila = find.ancestor(
    of: find.text(texto),
    matching: find.byWidgetPredicate(
      (widget) => widget is Container && widget.constraints != null,
    ),
  );
  return (tester.widget<Container>(fila.first).decoration! as BoxDecoration)
      .color;
}

void main() {
  final ejemplo = ejemplosCuentas[_ruta];

  testWidgets('con datos, el árbol pone la hija debajo y 16 más adentro', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert
    final grupo = tester.getTopLeft(find.text('5'));
    final hija = tester.getTopLeft(find.text('5101'));
    expect(hija.dx - grupo.dx, 16);
    expect(hija.dy, greaterThan(grupo.dy));
    expect(find.text('Sueldos y salarios'), findsOneWidget);
    expect(find.text('NOMBRE DE LA CUENTA'), findsOneWidget);
  });

  testWidgets('con datos, la fila de grupo va en chrome y 600', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert
    expect(_fondoDeLaFila(tester, 'Gastos'), _t.chrome);
    expect(_estilo(tester, 'Gastos').fontWeight, FontWeight.w600);
    expect(_fondoDeLaFila(tester, 'Vigilancia'), isNull);
    expect(_estilo(tester, 'Vigilancia').fontWeight, FontWeight.w400);
  });

  testWidgets('con datos, la cuenta inactiva va apagada en inmutable', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert
    expect(_estilo(tester, '5299').color, _t.inmutable);
    expect(_estilo(tester, 'Papelería (en desuso)').color, _t.inmutable);
    expect(_estilo(tester, '5204').color, _t.texto);
  });
}
