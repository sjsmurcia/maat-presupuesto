import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const _areas = '/empresas/emp-demo/areas';
const _centros = '/empresas/emp-demo/centros';
const _ti = '$_areas/a0000000-0000-0000-0000-000000000003';
const _renombrar = 'Renombrar Tecnología';
const _inactivar = 'Inactivar Tecnología';
const _consecuencia =
    'Tecnología conserva sus líneas, pero ya no recibe nada nuevo. No se '
    'borra.';

/// Las áreas de la demo y una inactiva, Archivo.
final List<Map<String, Object?>> _conUnaInactiva = [
  ...areasDemo,
  {
    'id': 'a0000000-0000-0000-0000-000000000099',
    'codigo': 'ARC',
    'nombre': 'Archivo',
    'area_superior_id': null,
    'activa': false,
  },
];

/// Monta la pestaña de áreas, con la API lista para renombrar y para
/// inactivar Tecnología, y con lo que traiga [respuestas].
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  Map<String, Object?> respuestas = const {},
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaCentros(),
    respuestas: {
      ...ejemplosCentros,
      _areas: _conUnaInactiva,
      _ti: null,
      '$_ti/inactivar': null,
      ...respuestas,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  await _tocar(tester, find.text('Áreas'));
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

/// Cuántas veces se volvió a pedir el catálogo, después de la carga.
int _vecesQueSeVolvioAPedir(ClienteHttpFalso cliente) =>
    cliente.leidas.where((ruta) => ruta == _centros).length - 1;

void main() {
  testWidgets('cada área ofrece renombrarla e inactivarla, tenues mientras '
      'su fila no se usa', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    for (final ayuda in [_renombrar, _inactivar]) {
      final boton = find.byTooltip(ayuda);
      expect(boton, findsOneWidget);
      expect(_opacidadesDe(tester, boton), contains(0.28));
    }
  });

  testWidgets('el diálogo de renombrar empieza con el nombre de hoy y dice '
      'que el código no cambia', (tester) async {
    // Arrange
    await _montar(tester);

    // Act
    await _tocar(tester, find.byTooltip(_renombrar));

    // Assert
    expect(find.text('Renombrar el área TI'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Tecnología'), findsOneWidget);
    expect(
      find.text('El código no cambia: con él la nombran las plantillas.'),
      findsOneWidget,
    );
  });

  testWidgets('al renombrarla, manda el nombre nuevo a la ruta de su id y '
      'vuelve a pedir el catálogo', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_renombrar));
    await tester.enterText(find.byType(TextField), 'Tecnología e innovación');
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Guardar el nombre'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, _ti);
    expect(enviado.cuerpo, {'nombre': 'Tecnología e innovación'});
    expect(_vecesQueSeVolvioAPedir(cliente), 1);
  });

  testWidgets('al inactivarla, pregunta, la manda y vuelve a pedir el '
      'catálogo', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_inactivar));
    final pregunta = [
      '¿Inactivar el área TI?',
      _consecuencia,
    ].map((texto) => find.text(texto).evaluate().length).toList();

    // Act
    await _tocar(tester, find.text('Inactivar'));

    // Assert
    expect(pregunta, [1, 1]);
    expect(cliente.enviados.single.ruta, '$_ti/inactivar');
    expect(_vecesQueSeVolvioAPedir(cliente), 1);
  });

  testWidgets('si la API la rechaza, su mensaje se lee en el diálogo, y al '
      'cerrarla no vuelve a pedir el catálogo', (tester) async {
    // Arrange
    const mensaje = 'El área TI tiene centros activos: CC-1600';
    final cliente = await _montar(
      tester,
      respuestas: {'$_ti/inactivar': const ErrorDeApi(409, mensaje)},
    );
    await _tocar(tester, find.byTooltip(_inactivar));
    await _tocar(tester, find.text('Inactivar'));
    final conMensaje = find.text(mensaje).evaluate().length;

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(conMensaje, 1);
    expect(_vecesQueSeVolvioAPedir(cliente), 0);
  });

  testWidgets('un área inactiva no se vuelve a inactivar: se ve a 0.45', (
    tester,
  ) async {
    // Arrange
    await _montar(tester);
    final boton = find.byTooltip('Inactivar Archivo');

    // Act
    await _tocar(tester, boton);

    // Assert
    expect(_opacidadesDe(tester, boton), contains(0.45));
    expect(find.text('¿Inactivar el área ARC?'), findsNothing);
  });

  for (final (accion, verbo) in [
    (_renombrar, 'Guardar el nombre'),
    (_inactivar, 'Inactivar'),
  ]) {
    testWidgets('sin catalogo.editar, «$accion» se ve a 0.45 y no abre el '
        'diálogo', (tester) async {
      // Arrange
      final sinEditar = empresaCon(
        permisos: permisosDelAnalista.difference({'catalogo.editar'}),
      );
      await _montar(tester, empresa: sinEditar);
      final boton = find.byTooltip(accion);

      // Act
      await _tocar(tester, boton);

      // Assert
      expect(_opacidadesDe(tester, boton), contains(0.45));
      expect(find.text(verbo), findsNothing);
    });
  }
}
