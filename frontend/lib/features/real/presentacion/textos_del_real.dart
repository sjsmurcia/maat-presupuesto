import 'package:intl/intl.dart';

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

final _cantidad = NumberFormat('#,##0', 'en_US');

/// El mes como lo escribe el lienzo: «octubre 2026».
String mesYAnio(int mes, int anio) => '${_meses[mes - 1]} $anio';

/// Una cantidad con la coma de miles, como los montos: «1,312».
String formatearCantidad(int cantidad) => _cantidad.format(cantidad);
