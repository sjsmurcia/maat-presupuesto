import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Lo real contra lo presupuestado en un rango, igual en el tablero y en
/// los reportes. La variación, el porcentaje y la lectura los calcula la API
/// (D100, D101 y D106): aquí solo se leen.
class Celda {
  const Celda({
    required this.presupuesto,
    required this.real,
    required this.variacion,
    required this.porcentaje,
    required this.lectura,
  });

  factory Celda.desdeJson(Map<String, Object?> json) => Celda(
    presupuesto: montoDesdeJson(json['presupuesto']),
    real: montoDesdeJson(json['real']),
    variacion: montoDesdeJson(json['variacion']),
    porcentaje: json['porcentaje'] as String?,
    lectura: json['lectura']! as String,
  );

  final Decimal presupuesto;
  final Decimal real;
  final Decimal variacion;

  /// Como lo manda la API, con 2 decimales; null con presupuesto cero.
  final String? porcentaje;
  final String lectura;
}
