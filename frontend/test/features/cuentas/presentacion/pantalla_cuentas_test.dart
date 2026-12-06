import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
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

  testWidgets('con datos, la cabecera cuenta las de detalle y el total', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert
    expect(find.text('10 cuentas de detalle · 15 en total'), findsOneWidget);
  });

  final tintas = {
    'INGRESO': _t.natIngreso,
    'COSTO': _t.natCosto,
    'GASTO': _t.natGasto,
  };
  for (final MapEntry(key: naturaleza, value: tinta) in tintas.entries) {
    testWidgets('con datos, la naturaleza $naturaleza va en su token', (
      tester,
    ) async {
      // Arrange y Act
      await _montar(tester, ejemplo);

      // Assert
      expect(_estilo(tester, naturaleza).color, tinta);
    });
  }

  testWidgets('con datos, una naturaleza sin token va en chip de contorno', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert: 1 y 1101 son de activo; 2 y 2101, de pasivo
    final contorno = find.byWidgetPredicate(
      (widget) => widget is MaatChip && widget.estado == null,
    );
    expect(contorno, findsNWidgets(4));
    expect(_estilo(tester, 'ACTIVO').color, _t.texto);
  });

  testWidgets('con datos, recibe presupuesto dice Sí o No según la API', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert: 4101, 5101, 5201 a 5204 y 6101 reciben; 5299 está inactiva
    expect(find.text('Sí'), findsNWidgets(7));
    expect(find.text('No'), findsNWidgets(8));
  });

  testWidgets('con datos, solo la cuenta inactiva lleva el chip INACTIVA', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, ejemplo);

    // Assert
    final inactivas = find.byWidgetPredicate(
      (widget) => widget is MaatChip && widget.estado == EstadoChip.inactiva,
    );
    expect(inactivas, findsOneWidget);
    expect(find.text('INACTIVA'), findsOneWidget);
  });

  testWidgets('sin cuentas, muestra el catálogo vacío de la empresa', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, const <Object?>[]);

    // Assert
    expect(
      find.text('Empresa Demo todavía no tiene catálogo de cuentas'),
      findsOneWidget,
    );
    expect(find.text('Sin cuentas todavía'), findsOneWidget);
    expect(find.text('CÓDIGO'), findsNothing);
  });

  testWidgets('si la API falla, muestra su mensaje y ofrece reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      const ErrorDeApi(404, 'No existe la empresa emp-demo'),
    );

    // Assert
    expect(
      find.text('No se pudo cargar el catálogo de cuentas'),
      findsOneWidget,
    );
    expect(find.text('No existe la empresa emp-demo'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Reintentar'), findsOneWidget);
  });
}
