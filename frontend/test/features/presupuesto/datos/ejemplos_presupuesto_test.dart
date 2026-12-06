import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/presupuesto_api.dart';

void main() {
  test(
    'los ejemplos de MP_CLIENTE=falso se leen como líneas de detalle',
    () async {
      // Arrange
      final api = PresupuestoApi(ClienteHttpFalso(ejemplosPresupuesto));

      // Act
      final lineas = await api.listarLineas(
        empresaId: idEmpresaDemo,
        anio: anioDemo,
      );

      // Assert
      expect(lineas.map((linea) => linea.cuenta), [
        '4101',
        '5101',
        '5101',
        '5101',
        '5201',
        '5202',
        '5203',
        '5204',
        '6101',
      ]);
    },
  );
}
