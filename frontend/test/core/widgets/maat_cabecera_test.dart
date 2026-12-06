import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';

import 'montar.dart';

const _titulo = 'Presupuesto';

final _cabecera = MaatCabecera(
  titulo: _titulo,
  estado: const MaatChip.conTexto('BORRADOR', TonoDeChip.borrador),
  filtros: const [SizedBox(width: 120, height: 34, child: Text('Área'))],
  acciones: [FilledButton(onPressed: () {}, child: const Text('Aprobar'))],
);

void main() {
  testWidgets('la cabecera muestra el título en 20/600', (tester) async {
    // Arrange y Act
    await montar(tester, _cabecera);

    // Assert
    final estilo = tester.widget<Text>(find.text(_titulo)).style!;
    expect(estilo.fontSize, 20);
    expect(estilo.fontWeight, FontWeight.w600);
  });

  testWidgets('la cabecera ancha deja el título a la izquierda y la acción '
      'a la derecha, dentro del padding de 24', (tester) async {
    // Arrange y Act
    await montar(tester, _cabecera);

    // Assert
    expect(tester.getTopLeft(find.text(_titulo)).dx, 24);
    expect(tester.getTopRight(find.byType(FilledButton)).dx, 800 - 24);
  });

  testWidgets('el chip de estado va junto al título, a 12', (tester) async {
    // Arrange y Act
    await montar(tester, _cabecera);

    // Assert
    final finDelTitulo = tester.getTopRight(find.text(_titulo)).dx;
    expect(tester.getTopLeft(find.byType(MaatChip)).dx, finDelTitulo + 12);
  });

  testWidgets('la cabecera a 360 de ancho baja los filtros y las acciones '
      'sin desbordarse', (tester) async {
    // Arrange
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Act
    await montar(tester, _cabecera);

    // Assert
    expect(tester.takeException(), isNull);
    final pieDelTitulo = tester.getBottomLeft(find.text(_titulo)).dy;
    expect(tester.getTopLeft(find.text('Área')).dy, greaterThan(pieDelTitulo));
    expect(tester.getTopLeft(find.text('Área')).dx, 24);
  });
}
