import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/lineas_a_mano_api.dart';

const _empresa = '/empresas/emp-demo';

void main() {
  test('las opciones de la línea traen solo lo que la recibe: cuentas con '
      'presupuesto, genéricos activos y áreas activas', () async {
    // Arrange
    final api = LineasAManoApi(
      ClienteHttpFalso({
        '$_empresa/cuentas': [
          {'codigo': '5', 'nombre': 'Gastos', 'recibe_presupuesto': false},
          {
            'codigo': '5201',
            'nombre': 'Energía',
            'recibe_presupuesto': true,
            'se_reparte': true,
          },
        ],
        '$_empresa/centros': [
          for (final (codigo, tipo, activo) in [
            ('CC-1910', 'GENERICO', true),
            ('CC-1920', 'GENERICO', false),
            ('CC-1000', 'ESPECIFICO', true),
          ])
            {
              'codigo': codigo,
              'nombre': 'Centro $codigo',
              'tipo': tipo,
              'area_id': 'area-adm',
              'activo': activo,
            },
        ],
        '$_empresa/areas': [
          {'id': 'area-adm', 'nombre': 'Administración', 'activa': true},
          {'id': 'area-vieja', 'nombre': 'Archivo', 'activa': false},
        ],
      }),
    );

    // Act
    final opciones = await api.opciones('emp-demo');

    // Assert: lo inactivo no recibe líneas nuevas (D58 y D74).
    expect(opciones.cuentas, {'5201': (nombre: 'Energía', seReparte: true)});
    expect(opciones.genericos, {
      'CC-1910': (nombre: 'Centro CC-1910', areaId: 'area-adm'),
    });
    expect(opciones.areas, {'area-adm': 'Administración'});
  });
}
