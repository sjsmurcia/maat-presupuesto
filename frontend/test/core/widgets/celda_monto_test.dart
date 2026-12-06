import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/celda_monto.dart';

import 'montar.dart';

/// El color con que se pinta el texto, ya mezclado con el tema.
Color? _colorPintado(WidgetTester tester, String texto) =>
    tester.renderObject<RenderParagraph>(find.text(texto)).text.style!.color;

void main() {
  testWidgets('un monto en cero se ve 0.00 en tenue al 60 %', (tester) async {
    // Arrange y Act
    await montar(tester, CeldaMonto(Decimal.zero));

    // Assert
    expect(
      _colorPintado(tester, '0.00'),
      TokensMaat.claro.tenue.withValues(alpha: 0.6),
    );
  });

  testWidgets('un monto con centavos se ve con miles en el color del texto', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, CeldaMonto(Decimal.parse('1234.56')));

    // Assert
    expect(_colorPintado(tester, '1,234.56'), TokensMaat.claro.texto);
  });

  testWidgets('un monto queda pegado a la derecha de su celda', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, CeldaMonto(Decimal.parse('-500')));

    // Assert
    expect(tester.getTopRight(find.text('(500.00)')).dx, 800);
  });

  testWidgets('un monto se escribe con cifras tabulares', (tester) async {
    // Arrange y Act
    await montar(tester, CeldaMonto(Decimal.parse('185000')));

    // Assert
    final estilo = tester.widget<Text>(find.text('185,000.00')).style!;
    expect(estilo.fontFeatures, [const FontFeature.tabularFigures()]);
  });
}
