import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';

void main() {
  test('las áreas de la demo traen los campos que manda la API', () {
    // Arrange: centros y cierre leen la misma ruta con todos sus campos.
    const campos = ['id', 'codigo', 'nombre', 'area_superior_id', 'activa'];

    // Assert
    for (final area in areasDemo) {
      expect(area.keys, unorderedEquals(campos));
    }
  });
}
