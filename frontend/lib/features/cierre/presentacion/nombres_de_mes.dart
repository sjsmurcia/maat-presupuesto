const _nombres = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// El nombre del mes en minúscula, como va dentro de una frase o en el
/// verbo de un botón («Cerrar octubre»).
String nombreDelMes(int mes) => _nombres[mes - 1];

/// El nombre al inicio de una frase: «Octubre 2026 está cerrado».
String nombreConMayuscula(int mes) {
  final nombre = nombreDelMes(mes);
  return '${nombre[0].toUpperCase()}${nombre.substring(1)}';
}
