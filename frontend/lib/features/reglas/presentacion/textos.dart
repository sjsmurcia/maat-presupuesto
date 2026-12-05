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

/// La fecha en la hora de quien mira: `20 ene 2026`.
String formatearFecha(DateTime fecha) {
  final local = fecha.toLocal();
  return '${local.day} ${mesCorto(local.month)} ${local.year}';
}

/// `A, B y C`, como se dice una lista en español.
String unirConY(List<String> partes) => partes.length < 2
    ? partes.join()
    : '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
