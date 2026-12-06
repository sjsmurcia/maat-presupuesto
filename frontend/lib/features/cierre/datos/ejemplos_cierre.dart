import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _empresa = '/empresas/$idEmpresaDemo';
const _ejercicio = '$_empresa/ejercicios/$anioDemo';

const _administracion = 'a0000000-0000-0000-0000-000000000001';
const _tecnologia = 'a0000000-0000-0000-0000-000000000003';
const _contabilidad = 'a0000000-0000-0000-0000-000000000004';

/// Las respuestas de ejemplo del cierre para `MP_CLIENTE=falso`, con datos
/// ficticios de la empresa demo: octubre abierto y septiembre cerrado. Los
/// widget tests las usan, así que sus montos son los que esperan.
///
/// Los centros y las reglas son los de la semilla (`scripts/semilla_demo.py`
/// y `scripts/ejercicio_demo.py`): la 5202 no tiene regla en CC-1910, la 5203
/// tiene fijos en CC-1910 y la 5204 se reparte desde CC-1920.
const ejemplosCierre = <String, Object?>{
  '$_empresa/areas': areasDemo,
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
        'cuenta': '5202',
        'area_id': _administracion,
        'centro': 'CC-1910',
        'origen': 'CC-1910',
        'destino': 'CENTRALIZADO',
        'motivo': 'SIN_REGLA',
        'presupuesto': '400.00',
        'real': '500.00',
      },
      {
        'cuenta': '5203',
        'area_id': _administracion,
        'centro': 'CC-1910',
        'origen': 'CC-1910',
        'destino': 'CENTRALIZADO',
        'motivo': 'NO_ALCANZA_PARA_LOS_FIJOS',
        'presupuesto': '0.00',
        'real': '2000.00',
      },
      {
        'cuenta': '5204',
        'area_id': _contabilidad,
        'centro': 'CC-1100',
        'origen': 'CC-1920',
        'destino': 'DISTRIBUIDO',
        'motivo': null,
        'presupuesto': '1000.00',
        'real': '1250.50',
      },
    ],
    'avisos': [
      {
        'generico': 'CC-1910',
        'cuenta': '5202',
        'motivo': 'SIN_REGLA',
        'presupuesto': '400.00',
        'real': '500.00',
      },
      {
        'generico': 'CC-1910',
        'cuenta': '5203',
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
        'cuenta': '5202',
        'area_id': _administracion,
        'centro': 'CC-1910',
        'origen': 'CC-1910',
        'destino': 'CENTRALIZADO',
        'motivo': 'SIN_REGLA',
        'presupuesto': '0.00',
        'real': '650.00',
      },
    ],
    'avisos': [
      {
        'generico': 'CC-1910',
        'cuenta': '5202',
        'motivo': 'SIN_REGLA',
        'presupuesto': '0.00',
        'real': '650.00',
      },
    ],
    'totales': {'presupuesto': '0.00', 'real': '9550.00'},
  },
};
