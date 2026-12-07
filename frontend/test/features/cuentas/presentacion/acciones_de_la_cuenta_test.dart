import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/pantalla_cuentas.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/cuentas';
const _renombrar = 'Renombrar 1101';

/// Monta el catálogo de ejemplo, con la API lista para renombrar la 1101.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaCuentas(),
    respuestas: {_ruta: ejemplosCuentas[_ruta], '$_ruta/1101': null},
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

/// Las opacidades que hay sobre [boton], de afuera hacia adentro.
Iterable<double> _opacidadesDe(WidgetTester tester, Finder boton) => tester
    .widgetList<Opacity>(
      find.ancestor(of: boton, matching: find.byType(Opacity)),
    )
    .map((opacidad) => opacidad.opacity);

void main() {
  testWidgets('cada cuenta ofrece renombrarla, tenue mientras su fila no '
      'se usa', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    final boton = find.byTooltip(_renombrar);
    expect(boton, findsOneWidget);
    expect(_opacidadesDe(tester, boton), contains(0.28));
  });

  testWidgets('al renombrarla, manda el nombre nuevo y vuelve a pedir el '
      'catálogo', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_renombrar));
    await tester.enterText(find.byType(TextField), 'Bancos nacionales');
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Guardar el nombre'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_ruta/1101');
    expect(enviado.cuerpo, {'nombre': 'Bancos nacionales'});
    expect(cliente.leidas.where((ruta) => ruta == _ruta).length, 2);
  });

  testWidgets('el diálogo empieza con el nombre de hoy y dice que el '
      'código no cambia', (tester) async {
    // Arrange
    await _montar(tester);

    // Act
    await _tocar(tester, find.byTooltip(_renombrar));

    // Assert
    expect(find.text('Renombrar la cuenta 1101'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Bancos'), findsOneWidget);
    expect(
      find.text('El código no cambia: con él se amarran lo real y las líneas.'),
      findsOneWidget,
    );
  });

  testWidgets('sin catalogo.editar, renombrar se ve a 0.45 y no abre el '
      'diálogo', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    await _montar(tester, empresa: sinEditar);
    final boton = find.byTooltip(_renombrar);

    // Act
    await _tocar(tester, boton);

    // Assert
    expect(_opacidadesDe(tester, boton), contains(0.45));
    expect(find.text('Guardar el nombre'), findsNothing);
  });
}
