import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/real/datos/carga_del_real.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';

void main() {
  test('CargaDelReal.desdeJson lee una carga reemplazada con quién la subió '
      'y cuándo', () {
    // Act
    final carga = CargaDelReal.desdeJson(
      historialDeEjemplo.last! as Map<String, Object?>,
    );

    // Assert
    expect(
      (carga.mes, carga.archivo, carga.subidoPor, carga.movimientos),
      (9, 'real-2026-09.xlsx', 'analista@ejemplo.edu', 1281),
    );
    expect(carga.subidoEn, DateTime.utc(2026, 10, 2, 15));
    expect(carga.esVigente, isFalse);
  });

  test('CargaDelReal.desdeJson lee una carga sin quién la subió y con '
      'microsegundos, como la manda Postgres', () {
    // Arrange
    final json = {
      ...historialDeEjemplo.last! as Map<String, Object?>,
      'subido_por': null,
      'subido_en': '2026-10-02T15:00:00.123456+00:00',
    };

    // Act
    final carga = CargaDelReal.desdeJson(json);

    // Assert
    expect(carga.subidoPor, isNull);
    expect(carga.subidoEn, DateTime.utc(2026, 10, 2, 15, 0, 0, 123, 456));
  });
}
