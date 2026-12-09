import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _empresa = '/empresas/$idEmpresaDemo';
const _administrador = {
  'id': 'rol-administrador',
  'codigo': 'administrador',
  'nombre': 'Administrador',
};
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

/// Los usuarios de la demo, como los manda `GET /empresas/{e}/usuarios`.
const List<Map<String, Object?>> usuariosDeEjemplo = [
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
];

/// Un correo de ejemplo que ya entra a otra empresa, para ver el aviso del
/// alta sin la API (D131).
const _correoDeOtraEmpresa = 'otra.empresa@ejemplo.edu';

/// El falso responde por ruta: el GET no manda cuerpo y lee la lista; el
/// POST del alta manda el usuario nuevo.
Object _listarODarDeAlta(Object? cuerpo) => switch (cuerpo) {
  null => usuariosDeEjemplo,
  {'email': final String email} => {
    'ya_tenia_cuenta': email == _correoDeOtraEmpresa,
  },
  _ => throw ArgumentError.value(cuerpo, 'cuerpo'),
};

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`:
/// los usuarios de la semilla de la demo (`scripts/semilla_demo.py`), los
/// tres roles del sistema con sus permisos y los nombres de los permisos de
/// las migraciones (D52, D131 y D135). Cambiar el rol, dar de alta, inactivar
/// y reactivar siempre funcionan, pero la lista de ejemplo no cambia.
const ejemplosUsuarios = <String, Object?>{
  '$_empresa/usuarios/usr-analista': null,
  '$_empresa/usuarios/usr-responsable': null,
  '$_empresa/usuarios/usr-segundo-analista': null,
  '$_empresa/usuarios/usr-analista/inactivar': null,
  '$_empresa/usuarios/usr-responsable/inactivar': null,
  '$_empresa/usuarios/usr-segundo-analista/inactivar': null,
  '$_empresa/usuarios/usr-analista/reactivar': null,
  '$_empresa/usuarios/usr-responsable/reactivar': null,
  '$_empresa/usuarios/usr-segundo-analista/reactivar': null,
  '$_empresa/usuarios': _listarODarDeAlta,
  '$_empresa/permisos': [
    {'codigo': 'catalogo.editar', 'nombre': 'Editar los catálogos'},
    {'codigo': 'cierre.ejecutar', 'nombre': 'Cerrar el mes'},
    {
      'codigo': 'empresas.crear',
      'nombre': 'Crear empresas',
      'es_solo_del_sistema': true,
    },
    {
      'codigo': 'presupuesto.ajustar',
      'nombre': 'Ajustar el presupuesto aprobado',
    },
    {'codigo': 'presupuesto.aprobar', 'nombre': 'Aprobar el presupuesto'},
    {'codigo': 'presupuesto.editar', 'nombre': 'Capturar el presupuesto'},
    {'codigo': 'presupuesto.ver', 'nombre': 'Ver el presupuesto'},
    {'codigo': 'real.cargar', 'nombre': 'Cargar lo real'},
    {'codigo': 'reglas.editar', 'nombre': 'Editar las reglas y las bases'},
    {'codigo': 'reportes.ver', 'nombre': 'Ver los reportes'},
    {'codigo': 'tablero.ver', 'nombre': 'Ver el tablero'},
    {
      'codigo': 'usuarios.editar',
      'nombre': 'Administrar los usuarios y sus roles',
    },
  ],
  '$_empresa/roles': [
    {
      ..._administrador,
      'es_sistema': true,
      'por_areas': false,
      'permisos': [
        'catalogo.editar',
        'cierre.ejecutar',
        'empresas.crear',
        'presupuesto.ajustar',
        'presupuesto.aprobar',
        'presupuesto.editar',
        'presupuesto.ver',
        'real.cargar',
        'reglas.editar',
        'reportes.ver',
        'tablero.ver',
        'usuarios.editar',
      ],
    },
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
        'reportes.ver',
        'tablero.ver',
        'usuarios.editar',
      ],
    },
    {
      ..._responsable,
      'es_sistema': true,
      'por_areas': true,
      'permisos': ['presupuesto.ver', 'reportes.ver', 'tablero.ver'],
    },
  ],
};
