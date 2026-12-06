/// La empresa ficticia de los ejemplos de `MP_CLIENTE=falso`. Cada
/// funcionalidad arma sus rutas de ejemplo con estos datos, para que el
/// recorrido sin la API cuadre de la elección de empresa al tablero.
const idEmpresaDemo = 'emp-demo';

/// El ejercicio actual de la empresa demo.
const anioDemo = 2026;

/// El mes abierto de la empresa demo: octubre, como en el lienzo.
const mesAbiertoDemo = 10;

/// Las áreas de la empresa demo, como las manda `GET /empresas/{e}/areas`:
/// las de la semilla (`scripts/semilla_demo.py`), con sus mismos ids. Las
/// leen los ejemplos de centros y de cierre, que piden la misma ruta.
const areasDemo = <Map<String, Object?>>[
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
];
