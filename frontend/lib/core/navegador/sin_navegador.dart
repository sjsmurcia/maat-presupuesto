import 'package:maat_presupuesto/core/navegador/memoria_de_la_pestana.dart';

/// Sin navegador no hay otras pestañas: la tarea corre sin esperar.
Future<T> enTurnoEntrePestanas<T>(Future<T> Function() tarea) => tarea();

/// Sin navegador no hay red que se caiga: siempre hay.
Stream<bool> cambiosDeLaRed() => Stream.value(true);

/// Sin navegador, la memoria dura lo que dura el objeto.
MemoriaDeLaPestana crearMemoriaDeLaPestana() => _MemoriaEnObjeto();

class _MemoriaEnObjeto implements MemoriaDeLaPestana {
  String? _empresa;

  @override
  String? leerEmpresa() => _empresa;

  @override
  void guardarEmpresa(String? id) => _empresa = id;
}
