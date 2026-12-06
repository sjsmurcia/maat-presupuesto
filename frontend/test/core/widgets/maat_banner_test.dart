import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'montar.dart';

const TokensMaat _t = TokensMaat.claro;
const _mensaje = 'La cuenta 5101 no tiene regla de distribución.';

/// Lo que pinta cada tono: color del texto y del ícono, fondo e ícono.
final _esperados = <TonoDeBanner, (Color, Color, IconData)>{
  TonoDeBanner.bloqueo: (_t.descuadre, _t.descuadreFondo, Symbols.error),
  TonoDeBanner.advertencia: (_t.borrador, _t.borradorFondo, Symbols.warning),
  TonoDeBanner.confirmacion: (_t.cuadra, _t.cuadraFondo, Symbols.check_circle),
  TonoDeBanner.contexto: (_t.info, _t.infoFondo, Symbols.info),
};

Finder _dentroDelBanner(Type tipo) => find.descendant(
  of: find.byType(MaatBanner),
  matching: find.byType(tipo),
);

void main() {
  test('la tabla de esperados cubre todos los tonos', () {
    expect(_esperados.keys.toSet(), TonoDeBanner.values.toSet());
  });

  for (final MapEntry(key: tono, value: esperado) in _esperados.entries) {
    final (tinta, fondo, icono) = esperado;

    testWidgets('el banner de ${tono.name} pinta la tinta y el fondo de su '
        'par de tokens, con su ícono', (tester) async {
      // Arrange y Act
      await montar(tester, MaatBanner(tono: tono, mensaje: _mensaje));

      // Assert
      final caja = tester.widget<Container>(_dentroDelBanner(Container));
      expect((caja.decoration! as BoxDecoration).color, fondo);
      expect(tester.widget<Icon>(find.byIcon(icono)).color, tinta);
      expect(tester.widget<Text>(find.text(_mensaje)).style!.color, tinta);
    });
  }

  testWidgets('el banner con título lo muestra en 600 sobre el mensaje', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      const MaatBanner(
        tono: TonoDeBanner.advertencia,
        titulo: 'Falta una regla',
        mensaje: _mensaje,
      ),
    );

    // Assert
    final titulo = find.text('Falta una regla');
    expect(tester.widget<Text>(titulo).style!.fontWeight, FontWeight.w600);
    expect(
      tester.getBottomLeft(titulo).dy,
      lessThan(tester.getTopLeft(find.text(_mensaje)).dy),
    );
  });

  testWidgets('el banner sin título muestra solo el mensaje', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      const MaatBanner(tono: TonoDeBanner.contexto, mensaje: _mensaje),
    );

    // Assert
    expect(_dentroDelBanner(Text), findsOneWidget);
  });

  testWidgets('el banner con una acción la muestra bajo el mensaje', (
    tester,
  ) async {
    // Arrange
    final accion = OutlinedButton(
      onPressed: () {},
      child: const Text('Crear la regla'),
    );

    // Act
    await montar(
      tester,
      MaatBanner(
        tono: TonoDeBanner.advertencia,
        mensaje: _mensaje,
        acciones: [accion],
      ),
    );

    // Assert
    expect(
      tester.getTopLeft(find.byType(OutlinedButton)).dy,
      greaterThan(tester.getBottomLeft(find.text(_mensaje)).dy),
    );
  });
}
