import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_pie_de_accion.dart';

import 'montar.dart';

const _resumen = '3 líneas con error';

final _acciones = <Widget>[
  OutlinedButton(onPressed: () {}, child: const Text('Descargar errores')),
  FilledButton(onPressed: () {}, child: const Text('Aprobar')),
];

void main() {
  testWidgets('el pie tiene fondo chrome y solo la línea de arriba en borde', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, MaatPieDeAccion(acciones: _acciones));

    // Assert
    final caja = tester.widget<Container>(
      find.descendant(
        of: find.byType(MaatPieDeAccion),
        matching: find.byType(Container),
      ),
    );
    final decoracion = caja.decoration! as BoxDecoration;
    final borde = decoracion.border! as Border;
    expect(decoracion.color, TokensMaat.claro.chrome);
    expect(borde.top.color, TokensMaat.claro.borde);
    expect(borde.bottom, BorderSide.none);
  });

  testWidgets('el pie con resumen lo deja a la izquierda y las acciones a la '
      'derecha, dentro del padding de 24', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      MaatPieDeAccion(inicio: const Text(_resumen), acciones: _acciones),
    );

    // Assert
    expect(tester.getTopLeft(find.text(_resumen)).dx, 24);
    expect(tester.getTopRight(find.byType(FilledButton)).dx, 800 - 24);
  });

  testWidgets('el pie sin inicio deja las acciones a la derecha', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, MaatPieDeAccion(acciones: _acciones));

    // Assert
    expect(tester.getTopRight(find.byType(FilledButton)).dx, 800 - 24);
  });

  testWidgets('el pie separa sus acciones 12', (tester) async {
    // Arrange y Act
    await montar(tester, MaatPieDeAccion(acciones: _acciones));

    // Assert
    final finDeLaPrimera = tester.getTopRight(find.byType(OutlinedButton)).dx;
    final inicioDeLaSegunda = tester.getTopLeft(find.byType(FilledButton)).dx;
    expect(inicioDeLaSegunda - finDeLaPrimera, 12);
  });
}
