import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/datos/version_nueva.dart';

void main() {
  test('aJson arma el cuerpo de POST …/reglas con los tres pedazos', () {
    // Arrange: entero a un centro, por toda la base y por algunos destinos.
    const version = VersionNueva(
      generico: 'CC-1910',
      cuenta: '5203',
      mesDesde: 10,
      fijos: [(centro: 'CC-1990', monto: '16000.00')],
      pedazos: [
        Pedazo(porcentaje: '40', centro: 'CC-1000'),
        Pedazo(porcentaje: '30', baseId: 'base-1', todaLaBase: true),
        Pedazo(porcentaje: '30', baseId: 'base-1', destinos: ['CC-1100']),
      ],
    );

    // Act
    final json = version.aJson();

    // Assert: los montos y los porcentajes van como se escribieron.
    expect(json, {
      'generico': 'CC-1910',
      'cuenta': '5203',
      'mes_desde': 10,
      'fijos': [
        {'centro': 'CC-1990', 'monto': '16000.00'},
      ],
      'pedazos': [
        {'porcentaje': '40', 'centro': 'CC-1000'},
        {
          'porcentaje': '30',
          'base_id': 'base-1',
          'toda_la_base': true,
          'destinos': <String>[],
        },
        {
          'porcentaje': '30',
          'base_id': 'base-1',
          'toda_la_base': false,
          'destinos': ['CC-1100'],
        },
      ],
    });
  });
}
