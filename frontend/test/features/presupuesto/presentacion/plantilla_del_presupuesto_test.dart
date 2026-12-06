import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _plantilla = '$rutaDelEjercicio/lineas/plantilla';

/// Monta el presupuesto con [respuestas] y un guardado falso; devuelve lo
/// que se guardó.
Future<List<(String, Uint8List)>> _montar(
  WidgetTester tester,
  Map<String, Object?> respuestas,
) async {
  final guardados = <(String, Uint8List)>[];
  await montarPantalla(
    tester,
    ProviderScope(
      overrides: [
        guardarArchivoProvider.overrideWithValue((nombre, bytes) async {
          guardados.add((nombre, bytes));
        }),
      ],
      child: const PantallaPresupuesto(),
    ),
    respuestas: respuestas,
  );
  await tester.pumpAndSettle();
  return guardados;
}

/// El presupuesto de ejemplo en [estado], o sin líneas, con su plantilla.
Map<String, Object?> _respuestas({
  String estado = 'BORRADOR',
  bool estaVacio = false,
}) => {
  ...ejemplosPresupuesto,
  rutaDeLaVista: estaVacio
      ? vistaCon(estado: estado, lineas: [], cuentas: [])
      : vistaCon(estado: estado),
  _plantilla: [0x50, 0x4B],
};

Finder _enLaCabecera(String texto) => find.descendant(
  of: find.byType(MaatCabecera),
  matching: find.text(texto),
);

Future<void> _descargar(WidgetTester tester) async {
  await tester.tap(find.text('Descargar la plantilla'));
  await tester.pumpAndSettle();
}

void main() {
  for (final estaVacio in [false, true]) {
    testWidgets('en el borrador, la cabecera descarga la plantilla '
        '(vacío: $estaVacio)', (tester) async {
      // Arrange y Act
      await _montar(tester, _respuestas(estaVacio: estaVacio));

      // Assert
      expect(_enLaCabecera('Descargar la plantilla'), findsOneWidget);
    });
  }

  testWidgets('lo aprobado no descarga la plantilla: cambia con ajustes', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, _respuestas(estado: 'APROBADO'));

    // Assert
    expect(find.text('Descargar la plantilla'), findsNothing);
    expect(_enLaCabecera('Ajuste presupuestario'), findsOneWidget);
  });

  testWidgets('un aprobado sin líneas no ofrece un ajuste', (tester) async {
    // Arrange y Act
    await _montar(tester, _respuestas(estado: 'APROBADO', estaVacio: true));

    // Assert
    expect(find.text('Ajuste presupuestario'), findsNothing);
  });

  testWidgets('guarda la plantilla del ejercicio con los bytes de la API', (
    tester,
  ) async {
    // Arrange
    final guardados = await _montar(tester, _respuestas());

    // Act
    await _descargar(tester);

    // Assert
    final (nombre, bytes) = guardados.single;
    expect(nombre, 'presupuesto-2026.xlsx');
    expect(bytes, [0x50, 0x4B]);
  });

  for (final estaVacio in [false, true]) {
    testWidgets('un rechazo de la plantilla se ve en un banner, y se quita al '
        'descargarla (vacío: $estaVacio)', (tester) async {
      // Arrange
      final respuestas = _respuestas(estaVacio: estaVacio);
      const rechazo = 'No tienes acceso a ninguna área de esta empresa.';
      respuestas[_plantilla] = const ErrorDeApi(403, rechazo);
      await _montar(tester, respuestas);

      // Act
      await _descargar(tester);
      final conRechazo = find.text(rechazo).evaluate().length;
      respuestas[_plantilla] = [0x50, 0x4B];
      await _descargar(tester);

      // Assert
      expect(conRechazo, 1);
      expect(find.text(rechazo), findsNothing);
    });
  }
}
