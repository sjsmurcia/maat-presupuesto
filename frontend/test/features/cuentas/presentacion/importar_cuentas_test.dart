import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/pantalla_cuentas.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/cuentas';
const _plantilla = '$_ruta/plantilla';

/// Monta el catálogo con [respuestas] y un guardado falso; devuelve lo que
/// se guardó. El test puede cambiar [respuestas] después de montar: el
/// falso las lee en cada pedido.
Future<List<(String, Uint8List)>> _montar(
  WidgetTester tester, {
  Map<String, Object?>? respuestas,
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final guardados = <(String, Uint8List)>[];
  await montarPantalla(
    tester,
    ProviderScope(
      overrides: [
        guardarArchivoProvider.overrideWithValue((nombre, bytes) async {
          guardados.add((nombre, bytes));
        }),
      ],
      child: const PantallaCuentas(),
    ),
    respuestas: respuestas ?? _respuestas(),
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return guardados;
}

Map<String, Object?> _respuestas({bool estaVacio = false}) => {
  _ruta: estaVacio ? <Object?>[] : ejemplosCuentas[_ruta],
  _plantilla: [0x50, 0x4B],
};

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto).first);
  await tester.pumpAndSettle();
}

void main() {
  for (final estaVacio in [false, true]) {
    testWidgets('la cabecera descarga la plantilla del catálogo '
        '(vacío: $estaVacio)', (tester) async {
      // Arrange y Act
      await _montar(tester, respuestas: _respuestas(estaVacio: estaVacio));

      // Assert
      final enLaCabecera = find.descendant(
        of: find.byType(MaatCabecera),
        matching: find.text('Descargar la plantilla'),
      );
      expect(enLaCabecera, findsOneWidget);
    });
  }

  testWidgets('guarda la plantilla del catálogo con los bytes de la API', (
    tester,
  ) async {
    // Arrange
    final guardados = await _montar(tester);

    // Act
    await _tocar(tester, 'Descargar la plantilla');

    // Assert
    final (nombre, bytes) = guardados.single;
    expect(nombre, 'plantilla-cuentas.xlsx');
    expect(bytes, [0x50, 0x4B]);
  });

  testWidgets('un rechazo de la plantilla se ve en un banner, y se quita al '
      'descargarla', (tester) async {
    // Arrange
    final respuestas = _respuestas();
    const rechazo = 'No tienes permiso para editar el catálogo.';
    respuestas[_plantilla] = const ErrorDeApi(403, rechazo);
    await _montar(tester, respuestas: respuestas);

    // Act
    await _tocar(tester, 'Descargar la plantilla');
    final conRechazo = find.text(rechazo).evaluate().length;
    respuestas[_plantilla] = [0x50, 0x4B];
    await _tocar(tester, 'Descargar la plantilla');

    // Assert
    expect(conRechazo, 1);
    expect(find.text(rechazo), findsNothing);
  });

  testWidgets('sin catalogo.editar, la plantilla se ve a 0.45 y no se '
      'descarga', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    final guardados = await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, 'Descargar la plantilla');

    // Assert
    final atenuada = tester.widget<Opacity>(
      find.ancestor(
        of: find.text('Descargar la plantilla'),
        matching: find.byType(Opacity),
      ),
    );
    expect(atenuada.opacity, 0.45);
    expect(guardados, isEmpty);
  });
}
