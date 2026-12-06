import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/chip_de_lectura.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/widgets/montar.dart';

const TokensMaat _t = TokensMaat.claro;

/// Lo que pinta cada lectura con 101.00 %: texto, ícono, tinta y fondo.
final _esperados = <String, (String, IconData, Color, Color)>{
  'SOBREGIRO': (
    '101.00 % SOBREGIRO',
    Symbols.arrow_upward,
    _t.descuadre,
    _t.descuadreFondo,
  ),
  'SUBEJECUCION': (
    '101.00 % SUBEJECUCIÓN',
    Symbols.arrow_downward,
    _t.borrador,
    _t.borradorFondo,
  ),
  'DENTRO': ('101.00 % DENTRO', Symbols.check, _t.cuadra, _t.cuadraFondo),
  'MAYOR_INGRESO': (
    '101.00 % MAYOR INGRESO',
    Symbols.arrow_upward,
    _t.cuadra,
    _t.cuadraFondo,
  ),
  'MENOR_INGRESO': (
    '101.00 % MENOR INGRESO',
    Symbols.arrow_downward,
    _t.descuadre,
    _t.descuadreFondo,
  ),
};

Celda _celda(String? porcentaje, String lectura) => Celda.desdeJson({
  'presupuesto': '100.00',
  'real': '101.00',
  'variacion': '1.00',
  'porcentaje': porcentaje,
  'lectura': lectura,
});

void main() {
  for (final MapEntry(key: lectura, value: (texto, icono, tinta, fondo))
      in _esperados.entries) {
    testWidgets('el chip de $lectura lleva su palabra, su ícono y su tono', (
      tester,
    ) async {
      // Arrange y Act
      await montar(
        tester,
        ChipDeLectura(_celda('101.00', lectura), conPalabra: true),
      );

      // Assert
      final caja = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(ChipDeLectura),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(tester.widget<Text>(find.text(texto)).style!.color, tinta);
      expect(tester.widget<Icon>(find.byIcon(icono)).color, tinta);
      expect((caja.decoration as BoxDecoration).color, fondo);
    });
  }

  testWidgets('el chip sin palabra muestra solo el porcentaje', (tester) async {
    // Arrange y Act
    await montar(tester, ChipDeLectura(_celda('125.00', 'SOBREGIRO')));

    // Assert
    expect(find.text('125.00 %'), findsOneWidget);
  });

  testWidgets('el chip sin porcentaje lo muestra con una raya (D100)', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      ChipDeLectura(_celda(null, 'SOBREGIRO'), conPalabra: true),
    );

    // Assert
    expect(find.text('— SOBREGIRO'), findsOneWidget);
  });
}
