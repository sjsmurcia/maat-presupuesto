import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const _centros = '/empresas/emp-demo/centros';
const _nuevo = 'Nuevo centro';

/// Monta los centros y las áreas de ejemplo, con la API lista para agregar
/// un centro: la ruta es la misma que la de la lista.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaCentros(),
    respuestas: ejemplosCentros,
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Finder _enLaCabecera(String texto) => find.descendant(
  of: find.byType(MaatCabecera),
  matching: find.text(texto),
);

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  final campo = find.descendant(
    of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
    matching: find.byType(TextField),
  );
  await tester.enterText(campo, texto);
  await tester.pump();
}

void main() {
  testWidgets('la cabecera ofrece «Nuevo centro» en la pestaña de centros, y '
      'no en la de áreas', (tester) async {
    // Arrange
    await _montar(tester);
    final enCentros = _enLaCabecera(_nuevo).evaluate().length;

    // Act
    await _tocar(tester, find.text('Áreas'));

    // Assert
    expect(enCentros, 1);
    expect(_enLaCabecera(_nuevo), findsNothing);
  });

  testWidgets('al agregarlo, lo manda a la API y vuelve a pedir el '
      'catálogo, con sus áreas para elegir', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, _enLaCabecera(_nuevo));
    await _escribir(tester, 'Código', 'CC-1930');
    await _escribir(tester, 'Nombre', 'Licencias de software');
    final areas = find.ancestor(
      of: find.text('Elige su área'),
      matching: find.byType(DropdownButton<String>),
    );
    await _tocar(tester, areas);
    await _tocar(tester, find.text('Tecnología').last);

    // Act
    await _tocar(tester, find.text('Agregar el centro'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, _centros);
    expect((enviado.cuerpo! as Map<String, Object?>)['codigo'], 'CC-1930');
    expect(cliente.leidas.where((ruta) => ruta == _centros).length, 2);
  });

  testWidgets('sin catalogo.editar, «Nuevo centro» se ve a 0.45 y no abre '
      'el diálogo', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, _enLaCabecera(_nuevo));

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(of: _enLaCabecera(_nuevo), matching: find.byType(Opacity)),
    );
    expect(atenuado.opacity, 0.45);
    expect(find.text('Agregar el centro'), findsNothing);
  });
}
