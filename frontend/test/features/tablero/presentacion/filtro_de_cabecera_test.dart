import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/filtro_de_cabecera.dart';

import '../../../core/widgets/montar.dart';

Future<void> _montarMes(WidgetTester tester, void Function(int) alElegir) =>
    montar(
      tester,
      FiltroDeCabecera(
        rotulo: 'Mes',
        ancho: 150,
        valor: 10,
        opciones: const {10: 'Octubre 2026', 9: 'Septiembre 2026'},
        alElegir: alElegir,
      ),
    );

void main() {
  testWidgets('el filtro muestra su rótulo y la opción elegida', (
    tester,
  ) async {
    // Arrange y Act
    await _montarMes(tester, (_) {});

    // Assert
    expect(find.text('MES'), findsOneWidget);
    expect(find.text('Octubre 2026'), findsOneWidget);
  });

  testWidgets('elegir una opción avisa su valor', (tester) async {
    // Arrange
    int? elegido;
    await _montarMes(tester, (mes) => elegido = mes);

    // Act
    await tester.tap(find.text('Octubre 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Septiembre 2026').last);
    await tester.pumpAndSettle();

    // Assert
    expect(elegido, 9);
  });
}
