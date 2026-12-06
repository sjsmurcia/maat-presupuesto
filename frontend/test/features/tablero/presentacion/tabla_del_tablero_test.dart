import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/tabla_del_tablero.dart';

import '../../../core/widgets/montar.dart';

/// La tabla de Tecnología en octubre, del ejemplo de la empresa demo.
Future<void> _montarTecnologia(WidgetTester tester) async {
  final tablero = Tablero.desdeJson(
    ejemplosTablero.values.single! as Map<String, Object?>,
  );
  final tecnologia = tablero.areas.single;
  await montar(
    tester,
    TablaDelTablero(
      meses: tablero.meses,
      cuentas: tecnologia.cuentas,
      totales: tecnologia.totales,
    ),
  );
}

void main() {
  testWidgets('la tabla da a cada cuenta sus montos, su variación y su '
      'lectura en el mes, el período y el acumulado', (tester) async {
    // Arrange y Act
    await _montarTecnologia(tester);

    // Assert: la 5204, que en el acumulado se quedó corta (D106).
    for (final texto in [
      '5204 Servicios en la nube',
      ...['18,000.00', '22,500.00', '4,500.00', '125.00 %'],
      ...['36,000.00', '40,950.00', '4,950.00', '113.75 %'],
      ...['180,000.00', '176,400.00', '(3,600.00)', '98.00 % DENTRO'],
    ]) {
      expect(find.text(texto), findsOneWidget, reason: texto);
    }
  });

  testWidgets('la tabla rotula cada rango con sus meses', (tester) async {
    // Arrange y Act
    await _montarTecnologia(tester);

    // Assert
    expect(find.text('MES · OCTUBRE'), findsOneWidget);
    expect(find.text('PERÍODO · SEP–OCT'), findsOneWidget);
    expect(find.text('ACUMULADO · ENE–OCT'), findsOneWidget);
  });

  testWidgets('al pie va el total de cada naturaleza, con su lectura (D107)', (
    tester,
  ) async {
    // Arrange y Act
    await _montarTecnologia(tester);

    // Assert
    for (final texto in [
      'Total de gastos',
      ...['128,000.00', '121,000.00', '(7,000.00)', '94.53 %'],
      ...['1,390,000.00', '1,271,200.00', '(118,800.00)', '91.45 % DENTRO'],
    ]) {
      expect(find.text(texto), findsOneWidget, reason: texto);
    }
  });
}
