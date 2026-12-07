/// El error de una fila de un archivo que se importa, con el número que
/// tiene en el archivo. Su mensaje viene de la API y se muestra tal cual.
class ErrorDeFila {
  const ErrorDeFila({required this.fila, required this.mensaje});

  factory ErrorDeFila.desdeJson(Map<String, Object?> json) => ErrorDeFila(
    fila: json['fila']! as int,
    mensaje: json['mensaje']! as String,
  );

  final int fila;
  final String mensaje;
}
