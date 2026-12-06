import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';

Map<String, Object?> _jsonDeLinea({String? generico}) => {
  'id': 'lin-1',
  'cuenta': '6301',
  'descripcion': 'Energía del edificio',
  'area_id': 'area-adm',
  'generico': generico,
  'montos': List.filled(12, '20000.00'),
  'total': '240000.00',
};

void main() {
  test('desdeJson con una línea lee sus datos y el dinero como Decimal', () {
    // Arrange
    final json = _jsonDeLinea(generico: 'EDIFICIO');

    // Act
    final linea = LineaDeDetalle.desdeJson(json);

    // Assert
    expect(linea.id, 'lin-1');
    expect(linea.cuenta, '6301');
    expect(linea.descripcion, 'Energía del edificio');
    expect(linea.areaId, 'area-adm');
    expect(linea.generico, 'EDIFICIO');
    expect(linea.montos, List.filled(12, Decimal.parse('20000.00')));
    expect(linea.total, Decimal.parse('240000.00'));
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
