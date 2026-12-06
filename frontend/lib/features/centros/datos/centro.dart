/// Un centro de costo o de beneficio, como lo manda
/// `GET /empresas/{e}/centros` (decisiones 8, 9 y 10).
class Centro {
  const Centro({
    required this.codigo,
    required this.nombre,
    required this.codigoSuperior,
    required this.tipo,
    required this.areaId,
    required this.activo,
  });

  factory Centro.desdeJson(Map<String, Object?> json) => Centro(
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
    codigoSuperior: json['codigo_superior'] as String?,
    tipo: json['tipo']! as String,
    areaId: json['area_id']! as String,
    activo: json['activo']! as bool,
  );

  final String codigo;
  final String nombre;

  /// Null en un centro de primer nivel, la unidad de negocio.
  final String? codigoSuperior;

  /// ESPECIFICO, GENERICO, INSTITUCIONAL o CEBE.
  final String tipo;

  /// El área responsable; en un genérico, la dueña del gasto compartido.
  final String areaId;
  final bool activo;
}
