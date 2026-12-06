import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';

const _administracion = 'a0000000-0000-0000-0000-000000000001';

Map<String, Object?> _jsonDeLinea({String? generico}) => {
  'id': 'lin-1',
  'cuenta': '5201',
  'descripcion': 'Energía eléctrica del edificio',
  'area_id': _administracion,
  'generico': generico,
  'montos': List.filled(12, '38000.00'),
  'total': '456000.00',
};

void main() {
  test('desdeJson con una línea lee sus datos y el dinero como Decimal', () {
    // Arrange
    final json = _jsonDeLinea(generico: 'CC-1910');

    // Act
    final linea = LineaDeDetalle.desdeJson(json);

    // Assert
    expect(linea.id, 'lin-1');
    expect(linea.cuenta, '5201');
    expect(linea.descripcion, 'Energía eléctrica del edificio');
    expect(linea.areaId, _administracion);
    expect(linea.generico, 'CC-1910');
    expect(linea.montos, List.filled(12, Decimal.parse('38000.00')));
    expect(linea.total, Decimal.parse('456000.00'));
  });

  test('desdeJson sin genérico deja el genérico en null', () {
    // Arrange
    final json = _jsonDeLinea();

    // Act
    final linea = LineaDeDetalle.desdeJson(json);

    // Assert: solo la línea de un gasto compartido dice su genérico (D29).
    expect(linea.generico, isNull);
  });
}
