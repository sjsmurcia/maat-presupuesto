import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';

/// Los dos árboles de la pantalla (D25), que entran cada uno por su
/// plantilla (D121). Su nombre es el de su ruta en la API.
enum Arbol { centros, areas }

/// Lo que agregaría el archivo de un árbol, sin guardar nada (D40): cuántos
/// entrarían y los errores de cada fila.
class VistaPreviaDelArbol {
  const VistaPreviaDelArbol({required this.cantidad, required this.errores});

  /// La API manda lo que entraría en la lista que lleva el nombre del
  /// [arbol]; la pantalla solo lo cuenta.
  factory VistaPreviaDelArbol.desdeJson(
    Arbol arbol,
    Map<String, Object?> json,
  ) => VistaPreviaDelArbol(
    cantidad: (json[arbol.name]! as List<Object?>).length,
    errores: [
      for (final error in json['errores']! as List<Object?>)
        ErrorDeFila.desdeJson(error! as Map<String, Object?>),
    ],
  );

  final int cantidad;
  final List<ErrorDeFila> errores;
}
