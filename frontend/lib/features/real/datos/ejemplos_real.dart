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

/// Las respuestas de ejemplo de la carga del real para `MP_CLIENTE=falso`,
/// con datos ficticios y las rutas de la empresa demo (`empresa_demo.dart`).
const ejemplosReal = <String, Object?>{
  '$_ruta/vista-previa': vistaPreviaSinErrores,
  _ruta: null,
};
