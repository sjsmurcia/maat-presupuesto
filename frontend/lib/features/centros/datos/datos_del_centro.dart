import 'package:maat_presupuesto/features/centros/datos/centro.dart';

/// Lo que se manda de un centro: todo lo que puede cambiar, que es todo
/// menos su código (D125). Uno nuevo lleva el código aparte.
class DatosDelCentro {
  const DatosDelCentro({
    required this.nombre,
    required this.codigoSuperior,
    required this.tipo,
    required this.areaId,
  });

  /// Lo que [centro] tiene hoy.
  factory DatosDelCentro.de(Centro centro) => DatosDelCentro(
    nombre: centro.nombre,
    codigoSuperior: centro.codigoSuperior,
    tipo: centro.tipo,
    areaId: centro.areaId,
  );

  final String nombre;

  /// Null en un centro de primer nivel, la unidad de negocio.
  final String? codigoSuperior;

  /// ESPECIFICO, GENERICO, INSTITUCIONAL o CEBE.
  final String tipo;

  /// El área responsable; en un genérico, la dueña del gasto compartido.
  final String areaId;

  Map<String, Object?> aJson() => {
    'nombre': nombre,
    'codigo_superior': codigoSuperior,
    'tipo': tipo,
    'area_id': areaId,
  };
}
