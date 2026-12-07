/// Sin navegador no hay otras pestañas: la tarea corre sin esperar.
Future<T> enTurnoEntrePestanas<T>(Future<T> Function() tarea) => tarea();
