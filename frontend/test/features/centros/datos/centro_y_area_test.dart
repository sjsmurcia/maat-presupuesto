import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';

void main() {
  test('Centro.desdeJson lee los campos de GET /centros tal cual', () {
    // Arrange
    const json = <String, Object?>{
      'codigo': 'CC-1920',
      'nombre': 'Nube compartida',
      'codigo_superior': 'CC-1600',
      'tipo': 'GENERICO',
      'area_id': 'a0000000-0000-0000-0000-000000000003',
      'activo': false,
    };

    // Act
    final centro = Centro.desdeJson(json);

    // Assert
    expect(
      (
        centro.codigo,
        centro.nombre,
        centro.codigoSuperior,
        centro.tipo,
        centro.areaId,
        centro.activo,
      ),
      (
        'CC-1920',
        'Nube compartida',
        'CC-1600',
        'GENERICO',
        'a0000000-0000-0000-0000-000000000003',
        false,
      ),
    );
  });

  test(
    'Area.desdeJson lee los campos de GET /areas, sin superior en la raíz',
    () {
      // Arrange
      const json = <String, Object?>{
        'id': 'a0000000-0000-0000-0000-000000000001',
        'codigo': 'ADM',
        'nombre': 'Administración',
        'area_superior_id': null,
        'activa': true,
      };

      // Act
      final area = Area.desdeJson(json);

      // Assert
      expect(
        (area.id, area.codigo, area.nombre, area.areaSuperiorId, area.activa),
        (
          'a0000000-0000-0000-0000-000000000001',
          'ADM',
          'Administración',
          null,
          true,
        ),
      );
    },
  );
}
