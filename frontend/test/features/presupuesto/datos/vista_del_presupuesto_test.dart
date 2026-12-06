import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';

import '../respuestas_de_prueba.dart';

final _vistaDeEjemplo =
    ejemplosPresupuesto[rutaDeLaVista]! as Map<String, Object?>;

void main() {
  test(
    'desdeJson con la vista lee el ejercicio, sus períodos y sus cifras',
    () {
      // Act
      final vista = VistaDelPresupuesto.desdeJson(_vistaDeEjemplo);

      // Assert
      expect((vista.anio, vista.estado), (2026, 'APROBADO'));
      expect(vista.periodos, [
        (desde: 1, hasta: 4),
        (desde: 5, hasta: 8),
        (desde: 9, hasta: 12),
      ]);
      expect(vista.total.porPeriodo, List.filled(3, Decimal.parse('500000')));
      expect(vista.cifras.compartido, Decimal.parse('240000.00'));
      expect(vista.cifras.responsables, 3);
    },
  );

  test(
    'desdeJson con las líneas lee su genérico, sus períodos y su anterior',
    () {
      // Act
      final lineas = VistaDelPresupuesto.desdeJson(_vistaDeEjemplo).lineas;

      // Assert: una línea que no existía el año anterior lo trae en null (D36).
      expect(lineas.map((l) => l.linea.generico), [null, null, 'EDIFICIO']);
      expect(
        lineas.first.fila.montos.porPeriodo.first,
        Decimal.parse('400000'),
      );
      expect(lineas.map((l) => l.fila.anterior), [
        Decimal.parse('1150000'),
        null,
        Decimal.parse('228000'),
      ]);
    },
  );

  test(
    'desdeJson con las cuentas lee el subtotal y el anterior de cada una',
    () {
      // Act
      final cuentas = VistaDelPresupuesto.desdeJson(_vistaDeEjemplo).cuentas;

      // Assert
      expect(cuentas.map((c) => c.cuenta), ['6101', '6205', '6301']);
      expect(cuentas[1].fila.montos.total, Decimal.parse('60000'));
      expect(cuentas[1].fila.anterior, Decimal.parse('54000'));
    },
  );

  for (final (cuentas, esperado) in [
    (const <Object?>[], true),
    // Una cuenta del año anterior sin líneas este año sale igual (D66).
    ((_vistaDeEjemplo['cuentas']! as List<Object?>).take(1).toList(), false),
  ]) {
    test(
      'estaVacio sin líneas y con ${cuentas.length} cuentas es $esperado',
      () {
        // Act
        final vista = VistaDelPresupuesto.desdeJson(
          vistaCon(lineas: const [], cuentas: cuentas),
        );

        // Assert
        expect(vista.estaVacio, esperado);
      },
    );
  }
}
