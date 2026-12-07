import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/pantalla_cuentas.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/cuentas';
const _verbo = 'Agregar la cuenta';

/// Monta el catálogo de ejemplo, o uno vacío, con la API lista para
/// agregar.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  bool estaVacio = false,
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final catalogo = estaVacio ? <Object?>[] : ejemplosCuentas[_ruta];
  final cliente = await montarPantalla(
    tester,
    const PantallaCuentas(),
    respuestas: {_ruta: catalogo},
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  final campo = find.descendant(
    of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
    matching: find.byType(TextField),
  );
  await tester.enterText(campo, texto);
  await tester.pump();
}

void main() {
  for (final (caso, estaVacio) in [('con cuentas', false), ('vacío', true)]) {
    testWidgets('la cabecera ofrece «Nueva cuenta» ($caso)', (tester) async {
      // Arrange y Act
      await _montar(tester, estaVacio: estaVacio);

      // Assert
      final enLaCabecera = find.descendant(
        of: find.byType(MaatCabecera),
        matching: find.text('Nueva cuenta'),
      );
      expect(enLaCabecera, findsOneWidget);
    });
  }

  testWidgets('al agregarla, la manda a la API y vuelve a pedir el '
      'catálogo, con sus cuentas como superiores', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Nueva cuenta'));
    await _escribir(tester, 'Código', '5210');
    await _escribir(tester, 'Nombre', 'Licencias de software');
    final naturalezas = find.ancestor(
      of: find.text('Elige su naturaleza'),
      matching: find.byType(DropdownButton<String>),
    );
    await _tocar(tester, naturalezas);
    await _tocar(tester, find.text('Gasto').last);
    await _tocar(tester, find.text('Ninguna: va en el primer nivel'));
    await _tocar(tester, find.text('5 · Gastos').last);

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, _ruta);
    expect((enviado.cuerpo! as Map<String, Object?>)['codigo_superior'], '5');
    expect(cliente.leidas.where((ruta) => ruta == _ruta).length, 2);
  });

  testWidgets('sin catalogo.editar, «Nueva cuenta» se ve a 0.45 y no abre '
      'el diálogo', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, find.text('Nueva cuenta'));

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(
        of: find.text('Nueva cuenta'),
        matching: find.byType(Opacity),
      ),
    );
    expect(atenuado.opacity, 0.45);
    expect(find.text(_verbo), findsNothing);
  });
}
