import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';

import '../respuestas_de_prueba.dart';

Map<String, Object?> _ajusteDeEjemplo(int i) =>
    (ejemplosPresupuesto[rutaDeLosAjustes]! as List<Object?>)[i]!
        as Map<String, Object?>;

void main() {
  test('desdeJson con uno aprobado lee quién lo registró y lo aprobó, y sus '
      'movimientos', () {
    // Act
    final ajuste = Ajuste.desdeJson(_ajusteDeEjemplo(0));

    // Assert
    expect(
      (ajuste.id, ajuste.tipo, ajuste.estado),
      (
        'aj-1',
        'TRASLADO',
        'APROBADO',
      ),
    );
    expect(ajuste.motivo, motivoDelTraslado);
    expect(ajuste.registradoPor, 'analista@ejemplo.edu');
    expect(ajuste.registradoEn, DateTime.utc(2026, 10, 5, 15, 30));
    expect(ajuste.aprobadoPor, 'segundo.analista@ejemplo.edu');
    expect(ajuste.movimientos, [
      (
        lineaId: 'lin-4',
        mes: 12,
        monto: Decimal.parse('-10000'),
        lineaNueva: null,
      ),
      (
        lineaId: 'lin-8',
        mes: 12,
        monto: Decimal.parse('10000'),
        lineaNueva: null,
      ),
    ]);
  });

  test('desdeJson con uno rechazado lee quién lo rechazó y su motivo', () {
    // Act
    final ajuste = Ajuste.desdeJson(_ajusteDeEjemplo(1));

    // Assert: el rechazo lleva su motivo (D116).
    expect(ajuste.estado, 'RECHAZADO');
    expect(ajuste.rechazadoPor, 'segundo.analista@ejemplo.edu');
    expect(
      ajuste.motivoDelRechazo,
      'El contrato nuevo todavía no está firmado',
    );
    expect(ajuste.aprobadoPor, isNull);
  });

  test('desdeJson con una anulación lee el ajuste que anula', () {
    // Arrange
    final json = {..._ajusteDeEjemplo(2), 'anula_id': 'aj-1'};

    // Act
    final ajuste = Ajuste.desdeJson(json);

    // Assert: se anula con el ajuste al revés, ligado al primero (D115).
    expect(ajuste.anulaId, 'aj-1');
  });

  test('desdeJson con un movimiento que propone una línea nueva la lee, sin '
      'línea todavía', () {
    // Arrange: la línea nace al aprobar el ajuste (D114).
    final json = {
      ..._ajusteDeEjemplo(2),
      'movimientos': [
        {
          'linea_id': null,
          'mes': 11,
          'monto': '6000.00',
          'linea_nueva': {
            'cuenta': '5204',
            'descripcion': 'Licencias de diseño',
            'area_id': 'a0000000-0000-0000-0000-000000000004',
            'generico': null,
          },
        },
      ],
    };

    // Act
    final movimiento = Ajuste.desdeJson(json).movimientos.single;

    // Assert
    expect(movimiento.lineaId, isNull);
    expect(movimiento.lineaNueva, (
      cuenta: '5204',
      descripcion: 'Licencias de diseño',
      areaId: 'a0000000-0000-0000-0000-000000000004',
      generico: null,
    ));
  });
}
