import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/encabezado_de_tabla.dart';

import 'montar.dart';

void main() {
  testWidgets('los títulos van en el estilo de encabezado, en tenue', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      const EncabezadoDeTabla(children: [Text('CÓDIGO'), Text('NOMBRE')]),
    );

    // Assert
    final estilo = tester
        .widget<RichText>(
          find.descendant(
            of: find.byType(Text).first,
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect(
      (estilo.fontSize, estilo.letterSpacing, estilo.color),
      (
        TipografiaMaat.encabezado.fontSize,
        TipografiaMaat.encabezado.letterSpacing,
        TokensMaat.claro.tenue,
      ),
    );
    expect(find.text('NOMBRE'), findsOneWidget);
  });
}
