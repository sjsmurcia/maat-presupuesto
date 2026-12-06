import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/archivos/plantilla_e_importacion.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/dialogo_de_importar.dart';

/// Lo que arma una pantalla con el archivo elegido: una vista previa sin
/// errores que se importa sin más.
Importacion _importacionDe(ArchivoElegido archivo) => (
  titulo: 'Importar líneas',
  archivo: archivo.nombre,
  nota: 'Entra entero o no entra.',
  verVistaPrevia: () async => (
    resumen: 'Las 2 líneas están bien.',
    verbo: 'Agregar las 2 líneas',
    errores: const <ErrorDeFila>[],
  ),
  importar: () async {},
);

/// Toca un botón que llama a [elegirEImportar] con [elegir] y devuelve lo
/// que dio, cuando lo da.
Future<List<bool>> _importar(WidgetTester tester, ElegirArchivo elegir) async {
  final resultados = <bool>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => unawaited(
              elegirEImportar(context, elegir, _importacionDe).then(
                resultados.add,
              ),
            ),
            child: const Text('Importar'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Importar'));
  await tester.pumpAndSettle();
  return resultados;
}

void main() {
  group('elegirEImportar', () {
    testWidgets('pide un csv o un xlsx y abre el diálogo con el archivo '
        'elegido', (tester) async {
      // Arrange
      final pedidas = <List<String>>[];

      // Act
      await _importar(tester, (extensiones) async {
        pedidas.add(extensiones);
        return (nombre: 'lineas.xlsx', bytes: Uint8List(0));
      });

      // Assert
      expect(pedidas.single, ['csv', 'xlsx']);
      expect(find.text('lineas.xlsx'), findsOneWidget);
      expect(find.text('Las 2 líneas están bien.'), findsOneWidget);
    });

    testWidgets('da true cuando el archivo entró', (tester) async {
      // Arrange
      final resultados = await _importar(
        tester,
        (_) async => (nombre: 'lineas.xlsx', bytes: Uint8List(0)),
      );

      // Act
      await tester.tap(find.text('Agregar las 2 líneas'));
      await tester.pumpAndSettle();

      // Assert
      expect(resultados, [true]);
    });

    testWidgets('sin archivo no abre el diálogo y da false', (tester) async {
      // Act
      final resultados = await _importar(tester, (_) async => null);

      // Assert
      expect(resultados, [false]);
      expect(find.text('Importar líneas'), findsNothing);
    });
  });

  group('guardarLaPlantilla', () {
    test('guarda con su nombre los bytes que bajó y da null', () async {
      // Arrange
      final guardados = <(String, Uint8List)>[];

      // Act
      final rechazo = await guardarLaPlantilla(
        (nombre, bytes) async => guardados.add((nombre, bytes)),
        nombre: 'presupuesto-2026.xlsx',
        descargar: () async => Uint8List.fromList([0x50, 0x4B]),
      );

      // Assert
      expect(rechazo, isNull);
      final (nombre, bytes) = guardados.single;
      expect(nombre, 'presupuesto-2026.xlsx');
      expect(bytes, [0x50, 0x4B]);
    });

    test('con un rechazo de la API da su mensaje y no guarda nada', () async {
      // Arrange
      final guardados = <String>[];
      const mensaje = 'No tienes acceso a ninguna área de esta empresa.';

      // Act
      final rechazo = await guardarLaPlantilla(
        (nombre, _) async => guardados.add(nombre),
        nombre: 'presupuesto-2026.xlsx',
        descargar: () => throw const ErrorDeApi(403, mensaje),
      );

      // Assert
      expect(rechazo, mensaje);
      expect(guardados, isEmpty);
    });
  });
}
