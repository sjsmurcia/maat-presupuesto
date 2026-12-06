import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/dialogo_de_importar.dart';

const VistaPreviaDelArchivo _sinErrores = (
  resumen: 'Las 2 líneas están bien.',
  verbo: 'Agregar las 2 líneas',
  errores: [],
);

const VistaPreviaDelArchivo _conUnError = (
  resumen: 'No se usa con errores.',
  verbo: 'Agregar las líneas',
  errores: [ErrorDeFila(fila: 3, mensaje: 'La cuenta 9999 no existe')],
);

/// Abre el diálogo con el archivo `lineas.xlsx` y devuelve lo que da al
/// cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  required Future<VistaPreviaDelArchivo> Function() verVistaPrevia,
  Future<void> Function()? importar,
}) async {
  late Future<bool> importado;
  await tester.pumpWidget(
    MaterialApp(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => importado = importarConDialogo(context, (
              titulo: 'Importar líneas',
              archivo: 'lineas.xlsx',
              nota: 'Entra entero o no entra.',
              verVistaPrevia: verVistaPrevia,
              importar: importar ?? () async {},
            )),
            child: const Text('Abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return importado;
}

double _opacidadDe(WidgetTester tester, String verbo) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('sin errores muestra el archivo, el resumen y deja importar', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, verVistaPrevia: () async => _sinErrores);

    // Assert
    expect(find.text('lineas.xlsx'), findsOneWidget);
    expect(
      find.text('vista previa: todavía no se guardó nada'),
      findsOneWidget,
    );
    expect(find.text('Las 2 líneas están bien.'), findsOneWidget);
    expect(_opacidadDe(tester, 'Agregar las 2 líneas'), 1);
  });

  testWidgets('con errores muestra cada fila con su mensaje y atenúa el '
      'verbo', (tester) async {
    // Arrange y Act
    await _abrir(tester, verVistaPrevia: () async => _conUnError);

    // Assert: con un error no entra ninguna fila.
    expect(find.text('El archivo tiene 1 fila con error'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('La cuenta 9999 no existe'), findsOneWidget);
    expect(find.text('No se usa con errores.'), findsNothing);
    expect(_opacidadDe(tester, 'Agregar las líneas'), 0.45);
  });

  testWidgets('un rechazo de la API en la vista previa se ve tal cual', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(
      tester,
      verVistaPrevia: () async =>
          throw const ErrorDeApi(422, 'El archivo no trae líneas'),
    );

    // Assert
    expect(find.text('El archivo no trae líneas'), findsOneWidget);
    expect(_opacidadDe(tester, 'Importar'), 0.45);
  });

  testWidgets('al importar cierra el diálogo y da true', (tester) async {
    // Arrange
    var veces = 0;
    final importado = await _abrir(
      tester,
      verVistaPrevia: () async => _sinErrores,
      importar: () async => veces++,
    );

    // Act
    await tester.tap(find.text('Agregar las 2 líneas'));
    await tester.pumpAndSettle();

    // Assert
    expect(veces, 1);
    expect(find.text('lineas.xlsx'), findsNothing);
    expect(await importado, isTrue);
  });

  testWidgets('mientras importa, el verbo se atenúa para no mandarlo dos '
      'veces', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    var veces = 0;
    await _abrir(
      tester,
      verVistaPrevia: () async => _sinErrores,
      importar: () {
        veces++;
        return enCamino.future;
      },
    );

    // Act
    await tester.tap(find.text('Agregar las 2 líneas'));
    await tester.pump();
    await tester.tap(find.text('Agregar las 2 líneas'), warnIfMissed: false);
    await tester.pump();

    // Assert
    expect(veces, 1);
    expect(_opacidadDe(tester, 'Agregar las 2 líneas'), 0.45);
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('un rechazo de la API al importar se ve tal cual y deja '
      'intentar de nuevo', (tester) async {
    // Arrange
    await _abrir(
      tester,
      verVistaPrevia: () async => _sinErrores,
      importar: () async =>
          throw const ErrorDeApi(409, 'El presupuesto ya está aprobado'),
    );

    // Act
    await tester.tap(find.text('Agregar las 2 líneas'));
    await tester.pumpAndSettle();

    // Assert: el diálogo sigue abierto, con el mensaje de la API.
    expect(find.text('El presupuesto ya está aprobado'), findsOneWidget);
    expect(_opacidadDe(tester, 'Agregar las 2 líneas'), 1);
  });

  testWidgets('con «Cancelar» cierra sin importar y da false', (tester) async {
    // Arrange
    var veces = 0;
    final importado = await _abrir(
      tester,
      verVistaPrevia: () async => _sinErrores,
      importar: () async => veces++,
    );

    // Act
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Assert
    expect(veces, 0);
    expect(await importado, isFalse);
  });
}
