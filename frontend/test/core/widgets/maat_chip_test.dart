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

/// Lo que pinta cada tono: color del texto, fondo y borde.
final _tonos = <TonoDeChip, (Color, Color?, Color?)>{
  TonoDeChip.cuadra: (_t.cuadra, _t.cuadraFondo, null),
  TonoDeChip.descuadre: (_t.descuadre, _t.descuadreFondo, null),
  TonoDeChip.borrador: (_t.borrador, _t.borradorFondo, null),
  TonoDeChip.inmutable: (_t.inmutable, _t.inmutableFondo, null),
  TonoDeChip.info: (_t.info, _t.infoFondo, null),
  TonoDeChip.contorno: (_t.texto, null, _t.borde),
  TonoDeChip.contornoAccion: (_t.accion, null, _t.accion),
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

  test('la tabla de tonos cubre todos los tonos', () {
    expect(_tonos.keys.toSet(), TonoDeChip.values.toSet());
  });

  for (final MapEntry(key: tono, value: esperado) in _tonos.entries) {
    final (tinta, fondo, borde) = esperado;

    testWidgets('el chip con tono ${tono.name} pinta su tinta, su fondo y '
        'su borde', (tester) async {
      // Arrange y Act
      await montar(tester, MaatChip.conTexto('VIGENTE', tono));

      // Assert
      final decoracion = _decoracion(tester);
      expect(tester.widget<Text>(find.text('VIGENTE')).style!.color, tinta);
      expect(decoracion.color, fondo);
      expect((decoracion.border as Border?)?.top.color, borde);
    });
  }
}
