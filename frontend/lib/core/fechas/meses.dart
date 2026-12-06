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

const _letrasDelCorto = 3;

/// El mes de 1 a 12 en minúscula, como va dentro de una frase o en el
/// verbo de un botón: «Cerrar octubre».
String nombreDelMes(int mes) => _nombres[mes - 1];

/// El mes al inicio de una frase: «Octubre 2026 está cerrado».
String nombreConMayuscula(int mes) {
  final nombre = nombreDelMes(mes);
  return '${nombre[0].toUpperCase()}${nombre.substring(1)}';
}

/// El mes como lo escribe el lienzo: «octubre 2026».
String mesYAnio(int mes, int anio) => '${nombreDelMes(mes)} $anio';

/// Las tres primeras letras del mes: «oct».
String mesCorto(int mes) => nombreDelMes(mes).substring(0, _letrasDelCorto);
