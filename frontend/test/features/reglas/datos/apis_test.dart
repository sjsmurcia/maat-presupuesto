import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/reglas/datos/bases_api.dart';
import 'package:maat_presupuesto/features/reglas/datos/reglas_api.dart';

void main() {
  test('listarVersiones pide las reglas del ejercicio en su ruta', () async {
    // Arrange: el falso responde solo en la ruta exacta.
    final cliente = ClienteHttpFalso({
      '/empresas/emp-1/ejercicios/2026/reglas': [
        {
          'id': 'rg-1',
          'generico': 'CC-1910',
          'cuenta': '5201',
          'mes_desde': 1,
          'creada_por': null,
          'creada_en': '2026-01-05T15:00:00+00:00',
          'reemplazada_en': null,
          'fijos': <Object?>[],
          'pedazos': [
            {'porcentaje': '100', 'centro': 'CC-1000'},
          ],
        },
      ],
    });

    // Act
    final versiones = await ReglasApi(cliente).listarVersiones('emp-1', 2026);

    // Assert
    expect([for (final v in versiones) v.id], ['rg-1']);
  });

  test('listarBases pide las bases de la empresa en su ruta', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/empresas/emp-1/bases': [
        {'id': 'base-1', 'nombre': 'Empleados', 'versiones': <Object?>[]},
      ],
    });

    // Act
    final bases = await BasesApi(cliente).listarBases('emp-1', 2026);

    // Assert
    expect([for (final base in bases) base.nombre], ['Empleados']);
  });
}
