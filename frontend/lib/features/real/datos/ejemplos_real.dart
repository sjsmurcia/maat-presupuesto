import 'package:maat_presupuesto/core/http/empresa_demo.dart';

// Es `rutaDelReal` de la empresa demo, escrita como constante.
const _ruta = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/real';

/// La vista previa de octubre sin errores: la que responde el falso, para
/// que el recorrido sin la API llegue a confirmar la carga.
const vistaPreviaSinErrores = <String, Object?>{
  'mes': mesAbiertoDemo,
  'movimientos': 1312,
  'ignoradas': 214,
  'errores': <Object?>[],
  'total': '4815345.90',
};

/// La vista previa de octubre con siete filas con error, con los mensajes
/// que da la API.
const vistaPreviaConErrores = <String, Object?>{
  'mes': mesAbiertoDemo,
  'movimientos': 1305,
  'ignoradas': 214,
  'errores': [
    {'fila': 14, 'mensaje': 'La cuenta 5299 no está en el catálogo'},
    {'fila': 88, 'mensaje': 'El centro CC-1950 no existe o está inactivo'},
    {
      'fila': 213,
      'mensaje':
          'La fecha 2026-09-30 es de otro mes: el archivo es del mes 10/2026',
    },
    {
      'fila': 407,
      'mensaje': 'El debe y el haber no pueden tener más de 2 decimales',
    },
    {'fila': 512, 'mensaje': 'La cuenta 52 es de grupo'},
    {
      'fila': 640,
      'mensaje': 'La cuenta 5209 lleva centro de costo o de beneficio',
    },
    {'fila': 1077, 'mensaje': 'La cuenta 5210 no está en el catálogo'},
  ],
  'total': '4790112.35',
};

/// El historial de 2026 de julio a septiembre: el primer archivo de
/// septiembre quedó reemplazado por el segundo (D41).
const historialDeEjemplo = <Object?>[
  {
    'id': 'carga-07',
    'mes': 7,
    'archivo': 'real-2026-07.csv',
    'subido_por': 'analista@ejemplo.edu',
    'subido_en': '2026-08-04T15:00:00+00:00',
    'ignoradas': 198,
    'movimientos': 1264,
    'reemplazada_en': null,
    'vigente': true,
  },
  {
    'id': 'carga-08',
    'mes': 8,
    'archivo': 'real-2026-08.xlsx',
    'subido_por': 'analista@ejemplo.edu',
    'subido_en': '2026-09-03T15:00:00+00:00',
    'ignoradas': 205,
    'movimientos': 1301,
    'reemplazada_en': null,
    'vigente': true,
  },
  {
    'id': 'carga-09b',
    'mes': 9,
    'archivo': 'real-2026-09-corregido.xlsx',
    'subido_por': 'analista@ejemplo.edu',
    'subido_en': '2026-10-06T15:00:00+00:00',
    'ignoradas': 211,
    'movimientos': 1287,
    'reemplazada_en': null,
    'vigente': true,
  },
  {
    'id': 'carga-09a',
    'mes': 9,
    'archivo': 'real-2026-09.xlsx',
    'subido_por': 'analista@ejemplo.edu',
    'subido_en': '2026-10-02T15:00:00+00:00',
    'ignoradas': 211,
    'movimientos': 1281,
    'reemplazada_en': '2026-10-06T15:00:00+00:00',
    'vigente': false,
  },
];

/// Las respuestas de ejemplo de la carga del real para `MP_CLIENTE=falso`,
/// con datos ficticios y las rutas de la empresa demo (`empresa_demo.dart`).
const ejemplosReal = <String, Object?>{
  '$_ruta/vista-previa': vistaPreviaSinErrores,
  // GET da el historial; el POST de la carga responde lo mismo, porque el
  // falso responde por ruta, y la pantalla no lee esa respuesta.
  _ruta: historialDeEjemplo,
};
