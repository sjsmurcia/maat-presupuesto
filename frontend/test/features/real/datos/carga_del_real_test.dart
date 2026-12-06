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
}
