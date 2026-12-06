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
        (desde: 1, hasta: 3),
        (desde: 4, hasta: 6),
        (desde: 7, hasta: 9),
        (desde: 10, hasta: 12),
      ]);
      expect(
        vista.total.porPeriodo,
        ['3921000', '4312000', '3921000', '4312000'].map(Decimal.parse),
      );
      expect(vista.cifras.compartido, Decimal.parse('2352000.00'));
      expect(vista.cifras.responsables, 4);
    },
  );

  test('desdeJson con las líneas lee su genérico y sus períodos', () {
    // Act
    final lineas = VistaDelPresupuesto.desdeJson(_vistaDeEjemplo).lineas;

    // Assert: solo las compartidas dicen su genérico (D29).
    expect(lineas.map((l) => l.linea.generico), [
      ...List.filled(4, null),
      ...List.filled(3, 'CC-1910'),
      'CC-1920',
      null,
    ]);
    expect(
      lineas[1].fila.montos.porPeriodo,
      ['555000', '740000', '555000', '740000'].map(Decimal.parse),
    );
  });

  test('desdeJson con una línea que ya existía lee su anterior, y una '
      'nueva lo trae en null', () {
    // Arrange: la semilla no tiene 2025, así que el anterior va aparte.
    final lineas = (_vistaDeEjemplo['lineas']! as List<Object?>)
        .cast<Map<String, Object?>>()
        .take(2);
    final json = vistaCon(
      lineas: [
        {...lineas.first, 'anterior': '5100000.00'},
        lineas.last,
      ],
    );

    // Act
    final vista = VistaDelPresupuesto.desdeJson(json);

    // Assert
    expect(vista.lineas.map((l) => l.fila.anterior), [
      Decimal.parse('5100000'),
      null,
    ]);
  });

  test('desdeJson con las cuentas lee el subtotal y el anterior de cada '
      'una', () {
    // Arrange
    final cuentas = (_vistaDeEjemplo['cuentas']! as List<Object?>)
        .cast<Map<String, Object?>>();
    final json = vistaCon(
      cuentas: [
        for (final cuenta in cuentas)
          {
            ...cuenta,
            'anterior': cuenta['cuenta'] == '5101' ? '5210000.00' : null,
          },
      ],
    );

    // Act
    final leidas = VistaDelPresupuesto.desdeJson(json).cuentas;

    // Assert
    expect(leidas.map((c) => c.cuenta), [
      '4101',
      '5101',
      '5201',
      '5202',
      '5203',
      '5204',
      '6101',
    ]);
    expect(leidas[1].fila.montos.total, Decimal.parse('5474000'));
    expect(leidas[1].fila.anterior, Decimal.parse('5210000'));
    expect(leidas.first.fila.anterior, isNull);
  });

  test('desdeJson con una línea ajustada lee sus ajustes aprobados con su '
      'motivo y su vigente', () {
    // Act
    final lineas = VistaDelPresupuesto.desdeJson(_vistaDeEjemplo).lineas;
    final sueldosDeTecnologia = lineas[3];

    // Assert: el traslado de diciembre baja esta línea (D118).
    expect(sueldosDeTecnologia.ajustes, [
      (
        ajusteId: 'aj-1',
        tipo: 'TRASLADO',
        motivo: motivoDelTraslado,
        mes: 12,
        monto: Decimal.parse('-10000.00'),
      ),
    ]);
    expect(sueldosDeTecnologia.vigente.meses.last, Decimal.parse('210000'));
    expect(sueldosDeTecnologia.vigente.total, Decimal.parse('1530000'));
  });

  test('desdeJson con una línea sin ajustes lee su vigente igual al '
      'original', () {
    // Act
    final ventas = VistaDelPresupuesto.desdeJson(_vistaDeEjemplo).lineas.first;

    // Assert
    expect(ventas.ajustes, isEmpty);
    expect(ventas.vigente.total, Decimal.parse('5400000'));
  });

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
