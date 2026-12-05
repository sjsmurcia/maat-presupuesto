const _meses = [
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

/// El nombre de un mes de 1 a 12, como lo manda la API.
String nombreDelMes(int mes) => _meses[mes - 1];

String mesCorto(int mes) => nombreDelMes(mes).substring(0, 3);
