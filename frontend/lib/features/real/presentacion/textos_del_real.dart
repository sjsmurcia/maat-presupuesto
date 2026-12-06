import 'package:intl/intl.dart';

final _cantidad = NumberFormat('#,##0', 'en_US');

/// Una cantidad con la coma de miles, como los montos: «1,312».
String formatearCantidad(int cantidad) => _cantidad.format(cantidad);
