import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _empresa = '/empresas/$idEmpresaDemo';
const _analista = {
  'id': 'rol-analista',
  'codigo': 'analista',
  'nombre': 'Analista de presupuesto',
};
const _responsable = {
  'id': 'rol-responsable',
  'codigo': 'responsable',
  'nombre': 'Responsable de área',
};

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`:
/// los usuarios de la semilla de la demo (`scripts/semilla_demo.py`) y los
/// dos roles del sistema, con sus permisos (D52 y D131). Cambiar el rol
/// siempre funciona, pero la lista de ejemplo no cambia.
const ejemplosUsuarios = <String, Object?>{
  '$_empresa/usuarios/usr-analista': null,
  '$_empresa/usuarios/usr-responsable': null,
  '$_empresa/usuarios/usr-segundo-analista': null,
  '$_empresa/usuarios': [
    {
      'id': 'usr-analista',
      'email': 'analista@ejemplo.edu',
      'rol': _analista,
      'areas': null,
      'activo': true,
    },
    {
      'id': 'usr-responsable',
      'email': 'responsable@ejemplo.edu',
      'rol': _responsable,
      'areas': ['a0000000-0000-0000-0000-000000000003'],
      'activo': true,
    },
    {
      'id': 'usr-segundo-analista',
      'email': 'segundo.analista@ejemplo.edu',
      'rol': _analista,
      'areas': null,
      'activo': true,
    },
  ],
  '$_empresa/roles': [
    {
      ..._analista,
      'es_sistema': true,
      'por_areas': false,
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
        'usuarios.editar',
      ],
    },
    {
      ..._responsable,
      'es_sistema': true,
      'por_areas': true,
      'permisos': ['presupuesto.ver', 'tablero.ver'],
    },
  ],
};
