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

/// Los centros de la empresa demo, como los manda `GET /empresas/{e}/centros`:
/// los de la semilla, con sus mismos códigos y áreas. Los leen los ejemplos
/// de centros y de reglas, que piden la misma ruta.
const centrosDemo = <Map<String, Object?>>[
  {
    'codigo': 'CB-0100',
    'nombre': 'Ventas',
    'codigo_superior': null,
    'tipo': 'CEBE',
    'area_id': 'a0000000-0000-0000-0000-000000000005',
    'activo': true,
    'recibe_de_reglas': false,
  },
  {
    'codigo': 'CC-1000',
    'nombre': 'Administración',
    'codigo_superior': null,
    'tipo': 'ESPECIFICO',
    'area_id': 'a0000000-0000-0000-0000-000000000001',
    'activo': true,
    'recibe_de_reglas': true,
  },
  {
    'codigo': 'CC-1100',
    'nombre': 'Contabilidad',
    'codigo_superior': 'CC-1000',
    'tipo': 'ESPECIFICO',
    'area_id': 'a0000000-0000-0000-0000-000000000004',
    'activo': true,
    'recibe_de_reglas': true,
  },
  {
    'codigo': 'CC-1600',
    'nombre': 'Tecnología',
    'codigo_superior': null,
    'tipo': 'ESPECIFICO',
    'area_id': 'a0000000-0000-0000-0000-000000000003',
    'activo': true,
    'recibe_de_reglas': true,
  },
  {
    'codigo': 'CC-1910',
    'nombre': 'Servicios Generales',
    'codigo_superior': null,
    'tipo': 'GENERICO',
    'area_id': 'a0000000-0000-0000-0000-000000000001',
    'activo': true,
    'recibe_de_reglas': false,
  },
  {
    'codigo': 'CC-1920',
    'nombre': 'Nube compartida',
    'codigo_superior': null,
    'tipo': 'GENERICO',
    'area_id': 'a0000000-0000-0000-0000-000000000003',
    'activo': true,
    'recibe_de_reglas': false,
  },
  {
    'codigo': 'CC-1990',
    'nombre': 'Gerencia general',
    'codigo_superior': null,
    'tipo': 'INSTITUCIONAL',
    'area_id': 'a0000000-0000-0000-0000-000000000001',
    'activo': true,
    'recibe_de_reglas': true,
  },
];
