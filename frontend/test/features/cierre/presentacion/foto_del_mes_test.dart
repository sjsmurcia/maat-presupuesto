import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/pantalla_cierre.dart';

import '../../../core/montar_pantalla.dart';

void main() {
  testWidgets('el mes abierto muestra su vista previa con los avisos y los '
      'montos de la API', (tester) async {
    // Arrange y Act
    await montarPantalla(
      tester,
      const PantallaCierre(),
      respuestas: ejemplosCierre,
    );
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Antes de cerrar octubre 2026'), findsOneWidget);
    expect(find.text('CC-1910 · cuenta 5202'), findsOneWidget);
    expect(
      find.text(
        'No tiene regla. Lo real (L 500.00) y lo presupuestado (L 400.00) '
        'quedan centralizados en el genérico, y los explica su dueño.',
      ),
      findsOneWidget,
    );
    expect(find.text('Vista previa del reparto'), findsOneWidget);
    expect(find.text('Contabilidad'), findsOneWidget);
    expect(find.text('CC-1920'), findsOneWidget);
    expect(find.text('9,000.00'), findsOneWidget);
    expect(find.text('1,250.50'), findsOneWidget);
    expect(find.text('10,400.00'), findsOneWidget);
    expect(find.text('3,750.50'), findsOneWidget);
  });

  testWidgets('un error de la API al cargar se muestra con su mensaje', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'Te falta el permiso cierre.ejecutar en esta empresa';
    final octubre = rutaDelCierre(idEmpresaDemo, anioDemo, mesAbiertoDemo);
    final respuestas = {
      ...ejemplosCierre,
      octubre: const ErrorDeApi(403, mensaje),
    };

    // Act
    await montarPantalla(
      tester,
      const PantallaCierre(),
      respuestas: respuestas,
    );
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('No se pudo cargar la foto del mes'), findsOneWidget);
    expect(find.text(mensaje), findsOneWidget);
  });
}
