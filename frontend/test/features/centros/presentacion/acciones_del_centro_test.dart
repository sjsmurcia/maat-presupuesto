import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const _centros = '/empresas/emp-demo/centros';
const _nube = '$_centros/CC-1920';
const _editar = 'Editar CC-1920';
const _inactivar = 'Inactivar CC-1920';
const _consecuencia =
    'Nube compartida conserva su historia, pero ya no recibe nada nuevo. No '
    'se borra.';

/// Los centros de la demo y uno inactivo, el CC-1999.
final List<Map<String, Object?>> _conUnInactivo = [
  ...centrosDemo,
  {
    'codigo': 'CC-1999',
    'nombre': 'Archivo',
    'codigo_superior': null,
    'tipo': 'ESPECIFICO',
    'area_id': centrosDemo.first['area_id'],
    'activo': false,
  },
];

/// Monta los centros, con la API lista para editar y para inactivar el
/// CC-1920, y con lo que traiga [respuestas].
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
      _centros: _conUnInactivo,
      _nube: null,
      '$_nube/inactivar': null,
      ...respuestas,
    },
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

/// Cuántas veces se volvió a pedir el catálogo, después de la carga.
int _vecesQueSeVolvioAPedir(ClienteHttpFalso cliente) =>
    cliente.leidas.where((ruta) => ruta == _centros).length - 1;

void main() {
  testWidgets('cada centro ofrece editarlo e inactivarlo, tenues mientras '
      'su fila no se usa', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    for (final ayuda in [_editar, _inactivar]) {
      final boton = find.byTooltip(ayuda);
      expect(boton, findsOneWidget);
      expect(_opacidadesDe(tester, boton), contains(0.28));
    }
  });

  testWidgets('al editarlo, manda lo cambiado a la ruta de su código y '
      'vuelve a pedir el catálogo', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_editar));
    await tester.enterText(
      find.widgetWithText(TextField, 'Nube compartida'),
      'Nube y licencias',
    );
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Guardar centro'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, _nube);
    expect(enviado.cuerpo, {
      'nombre': 'Nube y licencias',
      'codigo_superior': null,
      'tipo': 'GENERICO',
      'area_id': 'a0000000-0000-0000-0000-000000000003',
    });
    expect(_vecesQueSeVolvioAPedir(cliente), 1);
  });

  testWidgets('al inactivarlo, pregunta, lo manda y vuelve a pedir el '
      'catálogo', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_inactivar));
    final pregunta = [
      '¿Inactivar el centro CC-1920?',
      _consecuencia,
    ].map((texto) => find.text(texto).evaluate().length).toList();

    // Act
    await _tocar(tester, find.text('Inactivar'));

    // Assert
    expect(pregunta, [1, 1]);
    expect(cliente.enviados.single.ruta, '$_nube/inactivar');
    expect(_vecesQueSeVolvioAPedir(cliente), 1);
  });

  testWidgets('si la API lo rechaza, su mensaje se lee en el diálogo, y al '
      'cerrarlo no vuelve a pedir el catálogo', (tester) async {
    // Arrange
    const mensaje = 'El centro CC-1920 está en la regla RD-02';
    final cliente = await _montar(
      tester,
      respuestas: {'$_nube/inactivar': const ErrorDeApi(409, mensaje)},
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

  testWidgets('un centro inactivo no se vuelve a inactivar: se ve a 0.45', (
    tester,
  ) async {
    // Arrange
    await _montar(tester);
    final boton = find.byTooltip('Inactivar CC-1999');

    // Act
    await _tocar(tester, boton);

    // Assert
    expect(_opacidadesDe(tester, boton), contains(0.45));
    expect(find.text('¿Inactivar el centro CC-1999?'), findsNothing);
  });

  for (final (accion, delDialogo) in [
    (_editar, 'Guardar centro'),
    (_inactivar, '¿Inactivar el centro CC-1920?'),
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
      expect(find.text(delDialogo), findsNothing);
    });
  }
}
