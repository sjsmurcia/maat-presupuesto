import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/mayores_variaciones.dart';

import '../../../core/widgets/montar.dart';

VariacionDelMes _variacion(String cuenta, String variacion, String lectura) => (
  cuenta: cuenta,
  nombre: 'Cuenta $cuenta',
  celda: Celda.desdeJson({
    'presupuesto': '1000.00',
    'real': '1000.00',
    'variacion': variacion,
    'porcentaje': '100.00',
    'lectura': lectura,
  }),
);

void main() {
  testWidgets('muestra las cuentas en el orden de la API, con su variación y '
      'su lectura (D136)', (tester) async {
    // Arrange
    final variaciones = [
      _variacion('5101', '-11500.00', 'SUBEJECUCION'),
      _variacion('5204', '4500.00', 'SOBREGIRO'),
    ];

    // Act
    await montar(tester, MayoresVariaciones(variaciones, mes: 10));

    // Assert
    expect(find.text('MAYORES VARIACIONES DE OCTUBRE'), findsOneWidget);
    final primera = tester.getTopLeft(find.text('Cuenta 5101'));
    final segunda = tester.getTopLeft(find.text('Cuenta 5204'));
    expect(primera.dy, lessThan(segunda.dy));
    expect(find.text('(11,500.00)'), findsOneWidget);
    expect(find.text('4,500.00'), findsOneWidget);
  });

  testWidgets('sin variaciones dice que ninguna cuenta se apartó', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const MayoresVariaciones([], mes: 3));

    // Assert
    expect(
      find.text('Ninguna cuenta se apartó de lo presupuestado en marzo.'),
      findsOneWidget,
    );
  });
}
