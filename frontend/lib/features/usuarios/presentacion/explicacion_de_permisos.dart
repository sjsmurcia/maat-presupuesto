/// Qué deja hacer cada permiso, por su código: lo que hoy pide la API en sus
/// rutas (D30, D52, D83, D87, D131 y D135). Un permiso sin su fila se ve sin
/// explicación.
const Map<String, String> explicacionDelPermiso = {
  'catalogo.editar':
      'Agrega, cambia, inactiva e importa las cuentas, las áreas y los '
      'centros.',
  'cierre.ejecutar':
      'Ve el cierre del mes y lo cierra: guarda su foto, que ya no cambia, '
      'y abre el siguiente.',
  'empresas.crear':
      'Crea empresas nuevas desde la pantalla de elegir empresa, y queda '
      'como su administrador.',
  'presupuesto.ajustar':
      'Registra y anula ajustes al presupuesto aprobado; los aprueba otro '
      'usuario.',
  'presupuesto.aprobar':
      'Aprueba el presupuesto del año, y aprueba o rechaza los ajustes de '
      'otros.',
  'presupuesto.editar':
      'Crea el ejercicio y, mientras es borrador, captura, importa y borra '
      'líneas y fija los períodos.',
  'presupuesto.ver':
      'Consulta el presupuesto: los ejercicios, sus líneas y sus períodos.',
  'real.cargar':
      'Carga el archivo de lo real de un mes, que reemplaza la carga '
      'anterior.',
  'reglas.editar':
      'Ve, crea y carga por archivo las reglas de distribución y sus bases.',
  'reportes.ver': 'Ve los reportes de la ejecución por área.',
  'tablero.ver':
      'Ve el tablero y las reglas y bases que les reparten algo a sus áreas.',
  'usuarios.editar':
      'Da de alta usuarios, les cambia el rol, los inactiva o reactiva, y '
      'crea y edita los roles propios.',
};

/// La fila que no es un permiso, pero dice qué ve quien tiene el rol (D131).
const porAreas = 'Ve solo las áreas de su acceso';

/// Lo que cambia «por áreas» en lo que dejan ver los permisos (D52).
const explicacionDePorAreas =
    'Lo que dejan ver sus permisos, solo de sus áreas y sub-áreas; sin '
    'marcar, ve todas.';
