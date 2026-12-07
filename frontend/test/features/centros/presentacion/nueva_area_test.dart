import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const _areas = '/empresas/emp-demo/areas';
const _centros = '/empresas/emp-demo/centros';
const _nueva = 'Nueva área';

/// Monta la pestaña de áreas de ejemplo, con la API lista para agregar un
/// área: la ruta es la misma que la de la lista.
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
  await _tocar(tester, find.text('Áreas'));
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
  testWidgets('la cabecera ofrece «Nueva área» en la pestaña de áreas, en '
      'lugar de «Nuevo centro»', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(_enLaCabecera(_nueva), findsOneWidget);
    expect(_enLaCabecera('Nuevo centro'), findsNothing);
  });

  testWidgets('al agregarla, la manda a la API y vuelve a pedir el '
      'catálogo, con sus áreas como superiores', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, _enLaCabecera(_nueva));
    await _escribir(tester, 'Código', 'JUR');
    await _escribir(tester, 'Nombre', 'Jurídico');
    await _tocar(tester, find.text('Ninguna: va en el primer nivel'));
    await _tocar(tester, find.text('ADM · Administración').last);

    // Act
    await _tocar(tester, find.text('Agregar el área'));

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, _areas);
    expect(
      (enviado.cuerpo! as Map<String, Object?>)['area_superior_id'],
      'a0000000-0000-0000-0000-000000000001',
    );
    expect(cliente.leidas.where((ruta) => ruta == _centros).length, 2);
  });

  testWidgets('sin catalogo.editar, «Nueva área» se ve a 0.45 y no abre el '
      'diálogo', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, _enLaCabecera(_nueva));

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(of: _enLaCabecera(_nueva), matching: find.byType(Opacity)),
    );
    expect(atenuado.opacity, 0.45);
    expect(find.text('Agregar el área'), findsNothing);
  });
}
