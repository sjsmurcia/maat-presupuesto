import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`,
/// con datos ficticios y las rutas de la empresa demo (`empresa_demo.dart`).
/// Son las reglas y las bases de la semilla de la demo; la vigilancia no
/// tiene regla. Los centros son los que el editor ofrece para recibir.
const ejemplosReglas = <String, Object?>{
  '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/reglas': _versiones,
  '/empresas/$idEmpresaDemo/bases': _bases,
  '/empresas/$idEmpresaDemo/centros': centrosDemo,
};

const _analista = 'analista@ejemplo.test';
const _enero = '2026-01-05T15:00:00+00:00';
const _corregida = '2026-01-20T15:00:00+00:00';

const List<Map<String, Object?>> _versiones = [
  {
    'id': 'rg-5201-ene',
    'generico': 'CC-1910',
    'cuenta': '5201',
    'mes_desde': 1,
    'creada_por': _analista,
    'creada_en': _enero,
    'reemplazada_en': null,
    'fijos': <Object?>[],
    'pedazos': [_todosLosMetros],
  },
  {
    'id': 'rg-5201-oct',
    'generico': 'CC-1910',
    'cuenta': '5201',
    'mes_desde': 10,
    'creada_por': _analista,
    'creada_en': '2026-10-02T15:00:00+00:00',
    'reemplazada_en': null,
    'fijos': <Object?>[],
    'pedazos': [
      {
        'porcentaje': '100',
        'base_id': 'base-metros',
        'toda_la_base': false,
        'destinos': ['CC-1000', 'CC-1600'],
      },
    ],
  },
  {
    'id': 'rg-5203-ene-2',
    'generico': 'CC-1910',
    'cuenta': '5203',
    'mes_desde': 1,
    'creada_por': _analista,
    'creada_en': _corregida,
    'reemplazada_en': null,
    'fijos': [
      {'centro': 'CC-1990', 'monto': '15000.00'},
    ],
    'pedazos': [
      {'porcentaje': '40', 'centro': 'CC-1000'},
      {
        'porcentaje': '60',
        'base_id': 'base-metros',
        'toda_la_base': true,
        'destinos': <Object?>[],
      },
    ],
  },
  {
    'id': 'rg-5203-ene-1',
    'generico': 'CC-1910',
    'cuenta': '5203',
    'mes_desde': 1,
    'creada_por': _analista,
    'creada_en': _enero,
    'reemplazada_en': _corregida,
    'fijos': [
      {'centro': 'CC-1990', 'monto': '12000.00'},
    ],
    'pedazos': [
      {'porcentaje': '50', 'centro': 'CC-1000'},
      {'porcentaje': '50', 'centro': 'CC-1600'},
    ],
  },
  {
    'id': 'rg-5204-ene',
    'generico': 'CC-1920',
    'cuenta': '5204',
    'mes_desde': 1,
    'creada_por': _analista,
    'creada_en': _enero,
    'reemplazada_en': null,
    'fijos': <Object?>[],
    'pedazos': [
      {
        'porcentaje': '100',
        'base_id': 'base-usuarios',
        'toda_la_base': true,
        'destinos': <Object?>[],
      },
    ],
  },
];

const Map<String, Object?> _todosLosMetros = {
  'porcentaje': '100',
  'base_id': 'base-metros',
  'toda_la_base': true,
  'destinos': <Object?>[],
};

const List<Map<String, Object?>> _bases = [
  {
    'id': 'base-metros',
    'nombre': 'Metros cuadrados',
    'versiones': [
      {
        'id': 'vb-metros-ene',
        'mes_desde': 1,
        'creada_por': _analista,
        'creada_en': _enero,
        'reemplazada_en': null,
        'valores': [
          {'destino': 'CC-1000', 'valor': '120'},
          {'destino': 'CC-1100', 'valor': '45'},
          {'destino': 'CC-1600', 'valor': '60'},
          {'destino': 'CC-1990', 'valor': '25'},
        ],
      },
    ],
  },
  {
    'id': 'base-usuarios',
    'nombre': 'Usuarios de sistemas',
    'versiones': [
      {
        'id': 'vb-usuarios-ene',
        'mes_desde': 1,
        'creada_por': _analista,
        'creada_en': _enero,
        'reemplazada_en': null,
        'valores': [
          {'destino': 'CC-1000', 'valor': '9'},
          {'destino': 'CC-1100', 'valor': '6'},
          {'destino': 'CC-1600', 'valor': '12'},
          {'destino': 'CC-1990', 'valor': '3'},
        ],
      },
    ],
  },
];
