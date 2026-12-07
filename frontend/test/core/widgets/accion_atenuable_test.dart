import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';

import 'montar.dart';

double _opacidadDe(WidgetTester tester, String texto) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(texto), matching: find.byType(Opacity)),
    )
    .opacity;

ButtonStyle _estiloDe(WidgetTester tester) => tester
    .widget<ButtonStyleButton>(find.bySubtype<ButtonStyleButton>())
    .style!;

void main() {
  testWidgets('sin alTocar se ve a 0.45 con sus colores y el cursor '
      'bloqueado, y no se esconde', (tester) async {
    // Act
    await montar(tester, const AccionAtenuable(texto: 'Cerrar octubre 2026'));

    // Assert
    const apagado = {WidgetState.disabled};
    final estilo = _estiloDe(tester);
    expect(_opacidadDe(tester, 'Cerrar octubre 2026'), 0.45);
    expect(estilo.backgroundColor!.resolve(apagado), TokensMaat.claro.accion);
    expect(estilo.foregroundColor!.resolve(apagado), TokensMaat.claro.onAccion);
    expect(
      estilo.mouseCursor!.resolve(apagado),
      SystemMouseCursors.forbidden,
    );
  });

  testWidgets('con alTocar se ve entera y avisa al tocarla', (tester) async {
    // Arrange
    var toques = 0;
    await montar(
      tester,
      AccionAtenuable(texto: 'Elegir archivo', alTocar: () => toques++),
    );

    // Act
    await tester.tap(find.text('Elegir archivo'));

    // Assert
    expect((_opacidadDe(tester, 'Elegir archivo'), toques), (1, 1));
  });

  testWidgets('con icono y alto los lleva, sin cambiar el texto', (
    tester,
  ) async {
    // Act
    await montar(
      tester,
      const Center(
        child: AccionAtenuable(
          texto: 'Ajuste presupuestario',
          icono: Icons.swap_horiz,
          alto: 40,
        ),
      ),
    );

    // Assert
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
    expect(find.text('Ajuste presupuestario'), findsOneWidget);
    expect(_estiloDe(tester).minimumSize!.resolve({}), const Size(0, 40));
  });

  testWidgets('con borde, sin alTocar se ve a 0.45 con sus colores, su '
      'borde y el cursor bloqueado', (tester) async {
    // Act
    await montar(
      tester,
      const AccionAtenuable(
        texto: 'Descargar la plantilla',
        esSecundaria: true,
      ),
    );

    // Assert
    const apagado = {WidgetState.disabled};
    final estilo = _estiloDe(tester);
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(_opacidadDe(tester, 'Descargar la plantilla'), 0.45);
    expect(estilo.backgroundColor!.resolve(apagado), TokensMaat.claro.surface);
    expect(estilo.foregroundColor!.resolve(apagado), TokensMaat.claro.texto);
    expect(estilo.side!.resolve(apagado)!.color, TokensMaat.claro.borde);
    expect(
      estilo.mouseCursor!.resolve(apagado),
      SystemMouseCursors.forbidden,
    );
  });
}
