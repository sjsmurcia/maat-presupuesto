import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/real/presentacion/inicio_del_real.dart';

import '../../../core/widgets/montar.dart';

FilledButton _elegir(WidgetTester tester) =>
    tester.widget(find.widgetWithText(FilledButton, 'Elegir archivo'));

double _opacidadDeElegir(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(
        of: find.text('Elegir archivo'),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

void main() {
  for (final (mes, titulo) in [
    (10, 'Subir el real de octubre 2026'),
    (null, 'Subir el real'),
  ]) {
    testWidgets('con el mes abierto $mes dice «$titulo» y las columnas que '
        'espera', (tester) async {
      // Act
      await montar(
        tester,
        InicioDelReal(mes: mes, anio: 2026, alElegir: () {}),
      );

      // Assert
      expect(find.text(titulo), findsOneWidget);
      expect(find.text('centro_costo'), findsOneWidget);
      expect(find.text('descripcion_linea'), findsOneWidget);
    });
  }

  testWidgets('tocar «Elegir archivo» llama a alElegir', (tester) async {
    // Arrange
    var veces = 0;
    await montar(
      tester,
      InicioDelReal(mes: 10, anio: 2026, alElegir: () => veces++),
    );

    // Act
    await tester.tap(find.text('Elegir archivo'));

    // Assert
    expect(veces, 1);
    expect(_opacidadDeElegir(tester), 1);
  });

  testWidgets('sin alElegir, «Elegir archivo» se ve a 0.45 y no se puede '
      'tocar', (tester) async {
    // Act: así queda sin el permiso real.cargar
    await montar(
      tester,
      const InicioDelReal(mes: 10, anio: 2026, alElegir: null),
    );

    // Assert
    expect(_opacidadDeElegir(tester), 0.45);
    expect(_elegir(tester).onPressed, isNull);
  });

  testWidgets('el aviso va arriba de la zona del archivo', (tester) async {
    // Act
    await montar(
      tester,
      const InicioDelReal(
        mes: 10,
        anio: 2026,
        alElegir: null,
        aviso: Text('No se pudo leer el archivo CSV'),
      ),
    );

    // Assert
    final aviso = tester.getTopLeft(
      find.text('No se pudo leer el archivo CSV'),
    );
    final titulo = tester.getTopLeft(
      find.text('Subir el real de octubre 2026'),
    );
    expect(aviso.dy, lessThan(titulo.dy));
  });
}
