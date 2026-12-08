import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const rutaDeLasBases = '/empresas/emp-demo/bases';
const rutaDeLasVigencias =
    '/empresas/emp-demo/ejercicios/2026/bases/base-metros/vigencias';
const analista = 'analista@ejemplo.test';

/// Una base con su versión vigente desde enero y la que esa reemplazó.
const Map<String, Object?> baseDeMetros = {
  'id': 'base-metros',
  'nombre': 'Metros cuadrados',
  'versiones': [
    {
      'id': 'vb-2',
      'mes_desde': 1,
      'creada_por': analista,
      'creada_en': '2026-01-20T15:00:00+00:00',
      'reemplazada_en': null,
      'valores': [
        {'destino': 'CC-1000', 'valor': '120.5'},
        {'destino': 'CC-1100', 'valor': '0'},
      ],
    },
    {
      'id': 'vb-1',
      'mes_desde': 1,
      'creada_por': analista,
      'creada_en': '2026-01-05T15:00:00+00:00',
      'reemplazada_en': '2026-01-20T15:00:00+00:00',
      'valores': [
        {'destino': 'CC-1000', 'valor': '99'},
      ],
    },
  ],
};

/// La base de metros, los centros de la demo y el alta de una versión.
const respuestasDePrueba = <String, Object?>{
  rutaDeLasBases: [baseDeMetros],
  '/empresas/emp-demo/centros': centrosDemo,
  rutaDeLasVigencias: null,
};
