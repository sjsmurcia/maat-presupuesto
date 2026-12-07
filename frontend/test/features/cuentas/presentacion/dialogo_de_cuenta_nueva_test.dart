import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta_nueva.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/dialogo_de_cuenta_nueva.dart';

import '../../../core/widgets/montar.dart';

const _verbo = 'Agregar la cuenta';

EnArbol<Cuenta> _cuenta(String codigo, String nombre, {int nivel = 0}) => (
  elemento: Cuenta(
    codigo: codigo,
    nombre: nombre,
    codigoSuperior: null,
    naturaleza: 'GASTO',
    esDetalle: false,
    activa: true,
    recibePresupuesto: false,
  ),
  nivel: nivel,
);

final List<EnArbol<Cuenta>> _cuentas = [
  _cuenta('5', 'Gastos'),
  _cuenta('52', 'Operación', nivel: 1),
];

/// Abre el diálogo con [agregar] y devuelve lo que da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  Future<void> Function(CuentaNueva cuenta)? agregar,
}) async {
  late Future<bool> agregada;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => agregada = agregarCuentaConDialogo(
          context,
          cuentas: _cuentas,
          agregar: agregar ?? (_) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return agregada;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

/// Escribe [texto] en el campo del diálogo que lleva [rotulo].
Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  final campo = find.descendant(
    of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
    matching: find.byType(TextField),
  );
  await tester.enterText(campo, texto);
  await tester.pump();
}

/// Abre la lista que muestra [actual] y elige [opcion]. Toca la lista y no
/// su texto, porque una pista no recibe el toque.
Future<void> _elegir(WidgetTester tester, String actual, String opcion) async {
  final lista = find.ancestor(
    of: find.text(actual),
    matching: find.byType(DropdownButton<String>),
  );
  await _tocar(tester, lista);
  await _tocar(tester, find.text(opcion).last);
}

/// Llena lo que el formulario pide: código, nombre y naturaleza.
Future<void> _llenar(WidgetTester tester) async {
  await _escribir(tester, 'Código', ' 5210 ');
  await _escribir(tester, 'Nombre', 'Licencias de software ');
  await _elegir(tester, 'Elige su naturaleza', 'Gasto');
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  for (final (caso, codigo, nombre, naturaleza, opacidad) in [
    ('sin código', '  ', 'Licencias', 'Gasto', 0.45),
    ('sin nombre', '5210', '  ', 'Gasto', 0.45),
    ('sin naturaleza', '5210', 'Licencias', null, 0.45),
    ('con código, nombre y naturaleza', '5210', 'Licencias', 'Gasto', 1.0),
  ]) {
    testWidgets('$caso, el verbo se ve a $opacidad', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _escribir(tester, 'Código', codigo);
      await _escribir(tester, 'Nombre', nombre);
      if (naturaleza != null) {
        await _elegir(tester, 'Elige su naturaleza', naturaleza);
      }

      // Assert
      expect(_opacidadDelVerbo(tester), opacidad);
    });
  }

  testWidgets('agrega la cuenta con lo elegido, sin espacios a los lados, '
      'cierra y da true', (tester) async {
    // Arrange
    final agregadas = <Map<String, Object?>>[];
    final agregada = await _abrir(
      tester,
      agregar: (cuenta) async => agregadas.add(cuenta.aJson()),
    );
    await _llenar(tester);
    await _elegir(tester, 'Ninguna: va en el primer nivel', '52 · Operación');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(agregadas, [
      {
        'codigo': '5210',
        'nombre': 'Licencias de software',
        'codigo_superior': '52',
        'naturaleza': 'GASTO',
        'es_detalle': true,
      },
    ]);
    expect(await agregada, isTrue);
  });

  testWidgets('sin cuenta superior va en el primer nivel, y puede ser de '
      'grupo', (tester) async {
    // Arrange
    final agregadas = <CuentaNueva>[];
    await _abrir(tester, agregar: (cuenta) async => agregadas.add(cuenta));
    await _llenar(tester);
    await _tocar(tester, find.text('De grupo'));

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(agregadas.single.codigoSuperior, isNull);
    expect(agregadas.single.esDetalle, isFalse);
  });

  testWidgets('con «Cancelar» no agrega nada y da false', (tester) async {
    // Arrange
    final agregadas = <CuentaNueva>[];
    final agregada = await _abrir(
      tester,
      agregar: (cuenta) async => agregadas.add(cuenta),
    );
    await _llenar(tester);

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(agregadas, isEmpty);
    expect(await agregada, isFalse);
  });

  testWidgets('si la API la rechaza, su mensaje se lee en el diálogo y lo '
      'escrito se queda', (tester) async {
    // Arrange
    const mensaje = 'La cuenta 5210 ya existe';
    await _abrir(
      tester,
      agregar: (_) async => throw const ErrorDeApi(422, mensaje),
    );
    await _llenar(tester);

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(find.widgetWithText(TextField, ' 5210 '), findsOneWidget);
  });
}
