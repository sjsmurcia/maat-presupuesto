import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Una fila del presupuesto: cuenta × descripción × responsable, con sus 12
/// meses (D6 y D56). El total llega de la API: la pantalla no suma.
class LineaDeDetalle {
  const LineaDeDetalle({
    required this.id,
    required this.cuenta,
    required this.descripcion,
    required this.areaId,
    required this.generico,
    required this.montos,
    required this.total,
  });

  factory LineaDeDetalle.desdeJson(Map<String, Object?> json) => LineaDeDetalle(
    id: json['id']! as String,
    cuenta: json['cuenta']! as String,
    descripcion: json['descripcion']! as String,
    areaId: json['area_id']! as String,
    generico: json['generico'] as String?,
    montos: (json['montos']! as List<Object?>).map(montoDesdeJson).toList(),
    total: montoDesdeJson(json['total']),
  );

  final String id;
  final String cuenta;
  final String descripcion;

  /// El área responsable de la línea.
  final String areaId;

  /// El genérico de un gasto compartido; null en un gasto directo (D29).
  final String? generico;

  /// De enero a diciembre.
  final List<Decimal> montos;
  final Decimal total;
}
