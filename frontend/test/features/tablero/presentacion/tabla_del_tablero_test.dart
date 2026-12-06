import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/tabla_del_tablero.dart';

import '../../../core/widgets/montar.dart';
import '../respuestas.dart';

/// La tabla de Tecnología en octubre, del ejemplo de la empresa demo, con
/// los [avisos] y el total con sub-áreas que pida el test.
Future<void> _montarTecnologia(
  WidgetTester tester, {
  List<AvisoDelTablero> avisos = const [],
  bool conSubAreas = false,
}) async {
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
      avisos: avisos,
      totalesConSubAreas: conSubAreas ? tecnologia.totales : null,
    ),
  );
}

const _bandaDeAvisos = 'LO QUE QUEDÓ EN SUS GENÉRICOS';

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

  testWidgets('los avisos van al pie con su genérico, su cuenta, su motivo y '
      'lo presupuestado y lo real de cada rango (D110)', (tester) async {
    // Arrange
    final sinRegla = AvisoDelTablero.desdeJson(
      aviso('CC-1910', '5202', 'SIN_REGLA'),
    );

    // Act
    await _montarTecnologia(tester, avisos: [sinRegla]);

    // Assert
    final fila = find.text(
      'CC-1910 · cuenta 5202 · No tiene regla.',
      findRichText: true,
    );
    expect(find.text(_bandaDeAvisos), findsOneWidget);
    expect(
      tester.getTopLeft(fila).dy,
      greaterThan(tester.getTopLeft(find.text('Total de gastos')).dy),
    );
    for (final monto in ['400.00', '500.00', '1,000.00', '2,650.00']) {
      expect(find.text(monto), findsOneWidget);
    }
  });

  testWidgets('sin avisos no muestra la banda de los genéricos', (
    tester,
  ) async {
    // Arrange y Act
    await _montarTecnologia(tester);

    // Assert
    expect(find.text(_bandaDeAvisos), findsNothing);
  });

  testWidgets('el total con sub-áreas va debajo del propio, con su rótulo '
      '(D109)', (tester) async {
    // Arrange y Act
    await _montarTecnologia(tester, conSubAreas: true);

    // Assert
    final conSubAreas = find.text('Total de gastos con sub-áreas');
    expect(conSubAreas, findsOneWidget);
    expect(
      tester.getTopLeft(conSubAreas).dy,
      greaterThan(tester.getTopLeft(find.text('Total de gastos')).dy),
    );
  });

  testWidgets('sin sub-áreas no muestra el total con sub-áreas', (
    tester,
  ) async {
    // Arrange y Act
    await _montarTecnologia(tester);

    // Assert
    expect(find.text('Total de gastos con sub-áreas'), findsNothing);
  });
}
