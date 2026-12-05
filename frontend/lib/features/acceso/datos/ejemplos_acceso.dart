import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo del acceso para `MP_CLIENTE=falso`, con un
/// token ficticio. El login responde lo mismo a cualquier correo y
/// contraseña, y entra a la empresa demo como analista (D52).
const ejemplosAcceso = <String, Object?>{
  '/auth/login': {
    'access_token': 'tk-demo',
    'token_type': 'bearer',
    'expires_in': 900,
  },
  '/auth/logout': null,
  '/empresas': [
    {
      'id': idEmpresaDemo,
      'nombre': 'Empresa Demo',
      'rol': {'codigo': 'analista', 'nombre': 'Analista de presupuesto'},
      'permisos': [
        'catalogo.editar',
        'cierre.ejecutar',
        'presupuesto.ajustar',
        'presupuesto.aprobar',
        'presupuesto.editar',
        'presupuesto.ver',
        'real.cargar',
        'reglas.editar',
        'tablero.ver',
      ],
      'areas': null,
      'ejercicio_actual': anioDemo,
      'mes_abierto': mesAbiertoDemo,
      'estado_presupuesto': 'BORRADOR',
    },
  ],
};
