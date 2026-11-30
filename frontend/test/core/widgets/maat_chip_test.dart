import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';

import 'montar.dart';

const TokensMaat _t = TokensMaat.claro;

/// Lo que se espera de cada estado: texto, color del texto, fondo y borde.
/// Un fondo nulo es un chip de contorno; un borde nulo, uno relleno.
final _esperados = <EstadoChip, (String, Color, Color?, Color?)>{
  EstadoChip.abierto: ('ABIERTO', _t.cuadra, _t.cuadraFondo, null),
  EstadoChip.inactiva: ('INACTIVA', _t.inmutable, _t.inmutableFondo, null),
  EstadoChip.especifico: ('ESPECÍFICO', _t.texto, null, _t.borde),
  EstadoChip.generico: ('GENÉRICO', _t.accion, null, _t.accion),
  EstadoChip.institucional: (
    'INSTITUCIONAL',
    _t.inmutable,
    _t.inmutableFondo,
    null,
  ),
  EstadoChip.cebe: ('CEBE', _t.texto, null, _t.borde),
  EstadoChip.sinRegla: ('SIN REGLA', _t.borrador, _t.borradorFondo, null),
};

BoxDecoration _decoracion(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find.descendant(
                of: find.byType(MaatChip),
                matching: find.byType(DecoratedBox),
              ),
            )
            .decoration
        as BoxDecoration;

void main() {
  test('la tabla de esperados cubre todos los estados', () {
    expect(_esperados.keys.toSet(), EstadoChip.values.toSet());
  });

  for (final MapEntry(key: estado, value: esperado) in _esperados.entries) {
    final (texto, tinta, fondo, borde) = esperado;

    testWidgets('el chip $estado al montarse dice «$texto» en su color', (
      tester,
    ) async {
      // Arrange y Act
      await montar(tester, MaatChip(estado));

      // Assert
      final estilo = tester.widget<Text>(find.text(texto)).style!;
      expect(estilo.color, tinta);
      expect(estilo.fontSize, 11);
      expect(estilo.fontWeight, FontWeight.w600);
    });

    testWidgets('el chip $estado al montarse tiene su fondo y su borde', (
      tester,
    ) async {
      // Arrange y Act
      await montar(tester, MaatChip(estado));

      // Assert
      final decoracion = _decoracion(tester);
      expect(decoracion.color, fondo);
      expect((decoracion.border as Border?)?.top.color, borde);
      expect(decoracion.borderRadius, BorderRadius.circular(3));
    });
  }
}
