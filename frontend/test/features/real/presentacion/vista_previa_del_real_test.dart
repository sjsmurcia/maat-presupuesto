import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';
import 'package:maat_presupuesto/features/real/datos/vista_previa.dart';
import 'package:maat_presupuesto/features/real/presentacion/vista_previa_del_real.dart';

import '../../../core/widgets/montar.dart';

/// Monta la vista previa de [json] y devuelve las acciones que se tocaron.
Future<List<String>> _montar(
  WidgetTester tester,
  Map<String, Object?> json,
) async {
  tester.view
    ..physicalSize = const Size(1440, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final tocadas = <String>[];
  await montar(
    tester,
    VistaPreviaDelReal(
      nombre: 'real-2026-10.xlsx',
      vista: VistaPrevia.desdeJson(json),
      anio: 2026,
      alElegirOtro: () => tocadas.add('otro'),
      alConfirmar: () => tocadas.add('confirmar'),
    ),
  );
  return tocadas;
}

FilledButton _confirmar(WidgetTester tester) =>
    tester.widget(find.widgetWithText(FilledButton, 'Confirmar la carga'));

double _opacidadDeConfirmar(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(
        of: find.text('Confirmar la carga'),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

void main() {
  testWidgets('con errores muestra sus cifras y cada fila con el mensaje de '
      'la API tal cual', (tester) async {
    // Act
    await _montar(tester, vistaPreviaConErrores);

    // Assert
    expect(find.text('El archivo tiene 7 filas con error'), findsOneWidget);
    for (final cifra in ['L 4,790,112.35', '1,305', '214', '7']) {
      expect(find.text(cifra), findsOneWidget);
    }
    expect(find.text('1,077'), findsOneWidget);
    expect(find.text('La cuenta 5210 no está en el catálogo'), findsOneWidget);
    expect(
      find.text(
        'La fecha 2026-09-30 es de otro mes: el archivo es del mes 10/2026',
      ),
      findsOneWidget,
    );
  });

  testWidgets('con errores deja «Confirmar la carga» a 0.45 y sin acción, '
      'y ofrece subir el archivo corregido (D40)', (tester) async {
    // Act
    final tocadas = await _montar(tester, vistaPreviaConErrores);
    await tester.tap(find.text('Subir el archivo corregido'));

    // Assert
    expect(_opacidadDeConfirmar(tester), 0.45);
    expect(_confirmar(tester).onPressed, isNull);
    expect(tocadas, ['otro']);
  });

  testWidgets('con una sola fila con error lo dice en singular', (
    tester,
  ) async {
    // Act
    await _montar(tester, {
      ...vistaPreviaConErrores,
      'errores': [
        {'fila': 3, 'mensaje': 'La cuenta 52 es de grupo'},
      ],
    });

    // Assert
    expect(find.text('El archivo tiene 1 fila con error'), findsOneWidget);
  });

  testWidgets('sin errores muestra sus cifras y deja confirmar', (
    tester,
  ) async {
    // Arrange
    final tocadas = await _montar(tester, vistaPreviaSinErrores);

    // Act
    await tester.tap(find.text('Confirmar la carga'));

    // Assert
    for (final cifra in ['L 4,815,345.90', '1,312', '214', '0']) {
      expect(find.text(cifra), findsOneWidget);
    }
    expect(
      find.text('1,312 movimientos listos para octubre 2026.'),
      findsOneWidget,
    );
    expect(_opacidadDeConfirmar(tester), 1);
    expect(tocadas, ['confirmar']);
  });
}
