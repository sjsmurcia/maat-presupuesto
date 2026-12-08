import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _lineas = '$rutaDelEjercicio/lineas';
const _agregar = 'Agregar línea';
const _adm = 'a0000000-0000-0000-0000-000000000001';
const _con = 'a0000000-0000-0000-0000-000000000004';

/// Lo mínimo de los catálogos: una cuenta que no recibe presupuesto, un
/// ingreso, un gasto que se reparte y un genérico con su dueño.
const Map<String, Object?> _catalogos = {
  '/empresas/emp-demo/cuentas': [
    {'codigo': '5', 'nombre': 'Gastos', 'recibe_presupuesto': false},
    {
      'codigo': '4101',
      'nombre': 'Ventas de contado',
      'recibe_presupuesto': true,
      'se_reparte': false,
    },
    {
      'codigo': '5201',
      'nombre': 'Energía eléctrica',
      'recibe_presupuesto': true,
      'se_reparte': true,
    },
  ],
  '/empresas/emp-demo/centros': [
    {
      'codigo': 'CC-1910',
      'nombre': 'Edificio',
      'tipo': 'GENERICO',
      'area_id': _adm,
      'activo': true,
    },
  ],
};

Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  String estado = 'BORRADOR',
  Object? alAgregar = const <String, Object?>{},
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {
      ...ejemplosPresupuesto,
      ..._catalogos,
      rutaDeLaVista: vistaCon(estado: estado),
      _lineas: alAgregar,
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

/// Se toca la lista y no su texto, porque una pista no recibe el toque.
Future<void> _elegir(WidgetTester tester, String lista, String opcion) async {
  await _tocar(
    tester,
    find.ancestor(
      of: find.text(lista),
      matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
    ),
  );
  await _tocar(tester, find.text(opcion).last);
}

/// Una línea de contabilidad: la cuenta, la descripción y el responsable.
Future<void> _llenar(WidgetTester tester, {required String cuenta}) async {
  await _tocar(tester, find.text(_agregar));
  await _elegir(tester, 'Elige una cuenta', cuenta);
  await tester.enterText(find.byType(TextField).first, 'Ventas al crédito');
  await _elegir(tester, 'Elige un área', 'Contabilidad');
}

int _vecesQueSeLeyoLaVista(ClienteHttpFalso cliente) =>
    cliente.leidas.where((ruta) => ruta == rutaDeLaVista).length;

void main() {
  testWidgets('agregar con el total del año envía la línea, cierra el '
      'diálogo y vuelve a pedir el presupuesto', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _llenar(tester, cuenta: '4101 · Ventas de contado');
    await tester.enterText(find.byType(TextField).last, '120,000.00');
    await tester.pump();

    // Act
    await _tocar(tester, find.text(_agregar).last);

    // Assert: la API reparte el total parejo en los 12 meses (D56).
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', _lineas));
    expect(enviado.cuerpo, {
      'cuenta': '4101',
      'descripcion': 'Ventas al crédito',
      'area_id': _con,
      'generico': null,
      'total': '120000',
    });
    expect(find.text('Nueva línea de detalle'), findsNothing);
    expect(_vecesQueSeLeyoLaVista(cliente), 2);
  });

  testWidgets('mes por mes envía los 12 meses, y un mes en blanco va en '
      'cero', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _llenar(tester, cuenta: '4101 · Ventas de contado');
    await _tocar(tester, find.text('Mes por mes'));
    await tester.enterText(find.byType(TextField).at(6), '1,500.50');
    await tester.pump();

    // Act
    await _tocar(tester, find.text(_agregar).last);

    // Assert
    final cuerpo = cliente.enviados.single.cuerpo! as Map<String, Object?>;
    expect(cuerpo['montos'], [
      for (var mes = 1; mes <= 12; mes++) mes == 6 ? '1500.5' : '0',
    ]);
    expect(cuerpo.containsKey('total'), isFalse);
  });

  testWidgets('un gasto compartido pide su genérico y toma a su dueño como '
      'responsable (D9 y D29)', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _llenar(tester, cuenta: '5201 · Energía eléctrica');
    await tester.enterText(find.byType(TextField).last, '24,000.00');

    // Act
    await _tocar(tester, find.text('Es un gasto compartido'));
    await _elegir(tester, 'Elige un genérico', 'CC-1910 · Edificio');
    await _tocar(tester, find.text(_agregar).last);

    // Assert
    final cuerpo = cliente.enviados.single.cuerpo! as Map<String, Object?>;
    expect((cuerpo['generico'], cuerpo['area_id']), ('CC-1910', _adm));
  });

  testWidgets('un ingreso no ofrece genérico: no se reparte (D85)', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);
    await _llenar(tester, cuenta: '4101 · Ventas de contado');

    // Assert
    expect(find.text('Es un gasto compartido'), findsNothing);
  });

  testWidgets('un rechazo de la API se muestra tal cual, con el diálogo '
      'abierto', (tester) async {
    // Arrange
    const repetida =
        'Ya hay una línea 4101 «Ventas al crédito» de esa área en el '
        'ejercicio 2026';
    final cliente = await _montar(
      tester,
      alAgregar: const ErrorDeApi(409, repetida),
    );
    await _llenar(tester, cuenta: '4101 · Ventas de contado');
    await tester.enterText(find.byType(TextField).last, '120,000.00');
    await tester.pump();

    // Act
    await _tocar(tester, find.text(_agregar).last);

    // Assert: una línea repetida es un error (D35).
    expect(find.text(repetida), findsOneWidget);
    expect(find.text('Nueva línea de detalle'), findsOneWidget);
    expect(_vecesQueSeLeyoLaVista(cliente), 1);
  });

  testWidgets('sin presupuesto.editar, «Agregar línea» se ve a 0.45', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      empresa: empresaCon(permisos: {'presupuesto.ver'}),
    );

    // Assert
    final atenuado = tester.widget<Opacity>(
      find
          .ancestor(of: find.text(_agregar), matching: find.byType(Opacity))
          .first,
    );
    expect(atenuado.opacity, 0.45);
  });

  testWidgets('aprobado no ofrece agregar líneas: cambia con ajustes (D31)', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, estado: 'APROBADO');

    // Assert
    expect(find.text(_agregar), findsNothing);
  });
}
