import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Lo que entraría como el real del mes, sin guardar nada (D40): los
/// movimientos, las líneas de balance que se ignoran (D62) y los errores.
class VistaPrevia {
  const VistaPrevia({
    required this.mes,
    required this.movimientos,
    required this.ignoradas,
    required this.errores,
    required this.total,
  });

  factory VistaPrevia.desdeJson(Map<String, Object?> json) => VistaPrevia(
    mes: json['mes']! as int,
    movimientos: json['movimientos']! as int,
    ignoradas: json['ignoradas']! as int,
    errores: [
      for (final error in json['errores']! as List<Object?>)
        ErrorDeFila.desdeJson(error! as Map<String, Object?>),
    ],
    total: montoDesdeJson(json['total']),
  );

  final int mes;
  final int movimientos;
  final int ignoradas;
  final List<ErrorDeFila> errores;
  final Decimal total;

  bool get tieneErrores => errores.isNotEmpty;
}
