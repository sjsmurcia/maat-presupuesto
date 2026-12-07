import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Lo que agregaría un archivo al borrador, sin guardar nada (D40): cuántas
/// líneas, su total en el año y los errores de cada fila.
class VistaPreviaDeLineas {
  const VistaPreviaDeLineas({
    required this.lineas,
    required this.total,
    required this.errores,
  });

  factory VistaPreviaDeLineas.desdeJson(Map<String, Object?> json) =>
      VistaPreviaDeLineas(
        lineas: json['lineas']! as int,
        total: montoDesdeJson(json['total']),
        errores: [
          for (final error in json['errores']! as List<Object?>)
            ErrorDeFila.desdeJson(error! as Map<String, Object?>),
        ],
      );

  final int lineas;
  final Decimal total;
  final List<ErrorDeFila> errores;
}
