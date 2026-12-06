import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _empresa = '/empresas/$idEmpresaDemo';
const _ejercicio = '$_empresa/ejercicios/$anioDemo';

const _tecnologia = 'a0000000-0000-0000-0000-000000000003';
const _ventas = 'a0000000-0000-0000-0000-000000000005';

/// Las respuestas de ejemplo del cierre para `MP_CLIENTE=falso`, con datos
/// ficticios de la empresa demo: octubre abierto y septiembre cerrado. Los
/// widget tests las usan, así que sus montos son los que esperan.
///
/// Las áreas son las de los ejemplos de centros, iguales a la semilla de la
/// demo (`scripts/semilla_demo.py`): las dos pantallas leen la misma ruta.
const ejemplosCierre = <String, Object?>{
  '$_empresa/areas': [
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
  '$_ejercicio/meses/$mesAbiertoDemo/cierre': {
    'mes': mesAbiertoDemo,
    'cerrado': false,
    'filas': [
      {
        'cuenta': '5204',
        'area_id': _tecnologia,
        'centro': null,
        'origen': null,
        'destino': 'DIRECTO',
        'motivo': null,
        'presupuesto': '9000.00',
        'real': '0.00',
      },
      {
        'cuenta': '5204',
        'area_id': _tecnologia,
        'centro': 'CC-1920',
        'origen': 'CC-1920',
        'destino': 'CENTRALIZADO',
        'motivo': 'SIN_REGLA',
        'presupuesto': '400.00',
        'real': '500.00',
      },
      {
        'cuenta': '5204',
        'area_id': _tecnologia,
        'centro': 'CC-1930',
        'origen': 'CC-1930',
        'destino': 'CENTRALIZADO',
        'motivo': 'NO_ALCANZA_PARA_LOS_FIJOS',
        'presupuesto': '0.00',
        'real': '2000.00',
      },
      {
        'cuenta': '5204',
        'area_id': _ventas,
        'centro': 'CC-2100',
        'origen': 'CC-1900',
        'destino': 'DISTRIBUIDO',
        'motivo': null,
        'presupuesto': '1000.00',
        'real': '1250.50',
      },
    ],
    'avisos': [
      {
        'generico': 'CC-1920',
        'cuenta': '5204',
        'motivo': 'SIN_REGLA',
        'presupuesto': '400.00',
        'real': '500.00',
      },
      {
        'generico': 'CC-1930',
        'cuenta': '5204',
        'motivo': 'NO_ALCANZA_PARA_LOS_FIJOS',
        'presupuesto': '0.00',
        'real': '2000.00',
      },
    ],
    'totales': {'presupuesto': '10400.00', 'real': '3750.50'},
  },
  '$_ejercicio/meses/${mesAbiertoDemo - 1}/cierre': {
    'mes': mesAbiertoDemo - 1,
    'cerrado': true,
    'filas': [
      {
        'cuenta': '5204',
        'area_id': _tecnologia,
        'centro': 'CC-1600',
        'origen': 'CC-1600',
        'destino': 'DIRECTO',
        'motivo': null,
        'presupuesto': '0.00',
        'real': '8900.00',
      },
      {
        'cuenta': '5204',
        'area_id': _tecnologia,
        'centro': 'CC-1940',
        'origen': 'CC-1940',
        'destino': 'CENTRALIZADO',
        'motivo': 'BASE_SIN_VALORES',
        'presupuesto': '0.00',
        'real': '650.00',
      },
    ],
    'avisos': [
      {
        'generico': 'CC-1940',
        'cuenta': '5204',
        'motivo': 'BASE_SIN_VALORES',
        'presupuesto': '0.00',
        'real': '650.00',
      },
    ],
    'totales': {'presupuesto': '0.00', 'real': '9550.00'},
  },
};
