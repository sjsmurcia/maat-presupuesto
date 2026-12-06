import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`,
/// con los centros y las áreas de la semilla de la demo
/// (`scripts/semilla_demo.py`), con sus mismos ids.
const ejemplosCentros = <String, Object?>{
  '/empresas/$idEmpresaDemo/centros': [
    {
      'codigo': 'CB-0100',
      'nombre': 'Ventas',
      'codigo_superior': null,
      'tipo': 'CEBE',
      'area_id': 'a0000000-0000-0000-0000-000000000005',
      'activo': true,
    },
    {
      'codigo': 'CC-1000',
      'nombre': 'Administración',
      'codigo_superior': null,
      'tipo': 'ESPECIFICO',
      'area_id': 'a0000000-0000-0000-0000-000000000001',
      'activo': true,
    },
    {
      'codigo': 'CC-1100',
      'nombre': 'Contabilidad',
      'codigo_superior': 'CC-1000',
      'tipo': 'ESPECIFICO',
      'area_id': 'a0000000-0000-0000-0000-000000000004',
      'activo': true,
    },
    {
      'codigo': 'CC-1600',
      'nombre': 'Tecnología',
      'codigo_superior': null,
      'tipo': 'ESPECIFICO',
      'area_id': 'a0000000-0000-0000-0000-000000000003',
      'activo': true,
    },
    {
      'codigo': 'CC-1910',
      'nombre': 'Servicios Generales',
      'codigo_superior': null,
      'tipo': 'GENERICO',
      'area_id': 'a0000000-0000-0000-0000-000000000001',
      'activo': true,
    },
    {
      'codigo': 'CC-1920',
      'nombre': 'Nube compartida',
      'codigo_superior': null,
      'tipo': 'GENERICO',
      'area_id': 'a0000000-0000-0000-0000-000000000003',
      'activo': true,
    },
    {
      'codigo': 'CC-1990',
      'nombre': 'Gerencia general',
      'codigo_superior': null,
      'tipo': 'INSTITUCIONAL',
      'area_id': 'a0000000-0000-0000-0000-000000000001',
      'activo': true,
    },
  ],
  '/empresas/$idEmpresaDemo/areas': [
    {
      'id': 'a0000000-0000-0000-0000-000000000001',
      'codigo': 'ADM',
      'nombre': 'Administración',
      'area_superior_id': null,
      'activa': true,
    },
    {
      'id': 'a0000000-0000-0000-0000-000000000002',
      'codigo': 'COM',
      'nombre': 'Comercial',
      'area_superior_id': null,
      'activa': true,
    },
    {
      'id': 'a0000000-0000-0000-0000-000000000004',
      'codigo': 'CON',
      'nombre': 'Contabilidad',
      'area_superior_id': 'a0000000-0000-0000-0000-000000000001',
      'activa': true,
    },
    {
      'id': 'a0000000-0000-0000-0000-000000000003',
      'codigo': 'TI',
      'nombre': 'Tecnología',
      'area_superior_id': null,
      'activa': true,
    },
    {
      'id': 'a0000000-0000-0000-0000-000000000005',
      'codigo': 'VTA',
      'nombre': 'Ventas',
      'area_superior_id': 'a0000000-0000-0000-0000-000000000002',
      'activa': true,
    },
  ],
};
