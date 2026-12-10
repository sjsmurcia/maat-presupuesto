import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejemplos_reportes.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/tabla_de_cuentas.dart';

import '../../../core/widgets/montar.dart';

/// Las dos cuentas de Tecnología en octubre, del ejemplo de la demo.
List<CuentaDelReporte> get _cuentas => EjecucionPorArea.desdeJson(
  ejemplosReportes.values.first! as Map<String, Object?>,
).naturalezas.single.cuentas;

void main() {
  testWidgets('trae el mes y el acumulado de cada cuenta', (tester) async {
    // Arrange y Act
    await montar(tester, TablaDeCuentas(_cuentas, mes: 10));

    // Assert
    expect(find.text('MES · OCTUBRE'), findsOneWidget);
    expect(find.text('ACUMULADO · ENERO A OCTUBRE'), findsOneWidget);
    expect(find.text('5204 Servicios en la nube'), findsOneWidget);
    expect(find.text('22,500.00'), findsOneWidget);
    expect(find.text('176,400.00'), findsOneWidget);
  });

  testWidgets('en enero el acumulado es solo enero', (tester) async {
    // Arrange y Act
    await montar(tester, TablaDeCuentas(_cuentas, mes: 1));

    // Assert
    expect(find.text('ACUMULADO · ENERO'), findsOneWidget);
  });
}
