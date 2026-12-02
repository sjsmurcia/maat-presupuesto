import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'montar.dart';

const _titulo = 'Tu usuario no tiene empresas asignadas';
const _cuerpo = 'Pídele acceso al administrador de tu firma.';

MaatEstado _estado({List<Widget> acciones = const []}) => MaatEstado(
  icono: Symbols.lock,
  titulo: _titulo,
  cuerpo: _cuerpo,
  acciones: acciones,
);

void main() {
  testWidgets('el estado al montarse muestra título, cuerpo e ícono de 24', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, _estado());

    // Assert
    expect(find.text(_titulo), findsOneWidget);
    expect(find.text(_cuerpo), findsOneWidget);
    expect(tester.widget<Icon>(find.byIcon(Symbols.lock)).size, 24);
  });

  testWidgets('el estado al montarse usa 14/600 en el título y 12.5 tenue en '
      'el cuerpo', (tester) async {
    // Arrange y Act
    await montar(tester, _estado());

    // Assert
    final titulo = tester.widget<Text>(find.text(_titulo)).style!;
    final cuerpo = tester.widget<Text>(find.text(_cuerpo)).style!;
    expect(titulo.fontSize, 14);
    expect(titulo.fontWeight, FontWeight.w600);
    expect(cuerpo.fontSize, 12.5);
    expect(cuerpo.color, TokensMaat.claro.tenue);
  });

  testWidgets('el estado en un espacio grande queda arriba a la izquierda, '
      'no centrado', (tester) async {
    // Arrange y Act
    await montar(tester, _estado());

    // Assert
    expect(tester.getTopLeft(find.byIcon(Symbols.lock)), Offset.zero);
  });

  testWidgets('el estado con dos acciones muestra las dos', (tester) async {
    // Arrange
    final acciones = [
      FilledButton(onPressed: () {}, child: const Text('Traer de Maat')),
      OutlinedButton(
        onPressed: () {},
        child: const Text('Importar con la plantilla'),
      ),
    ];

    // Act
    await montar(tester, _estado(acciones: acciones));

    // Assert
    expect(find.text('Traer de Maat'), findsOneWidget);
    expect(find.text('Importar con la plantilla'), findsOneWidget);
  });

  testWidgets('el estado sin acciones no muestra ningún botón', (tester) async {
    // Arrange y Act
    await montar(tester, _estado());

    // Assert
    expect(find.byType(ButtonStyleButton), findsNothing);
  });
}
