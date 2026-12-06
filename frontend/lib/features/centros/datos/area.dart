/// Un área de la empresa, como la manda `GET /empresas/{e}/areas`
/// (decisiones 25 y 49).
class Area {
  const Area({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.areaSuperiorId,
    required this.activa,
  });

  factory Area.desdeJson(Map<String, Object?> json) => Area(
    id: json['id']! as String,
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
    areaSuperiorId: json['area_superior_id'] as String?,
    activa: json['activa']! as bool,
  );

  final String id;
  final String codigo;
  final String nombre;

  /// Null en un área de primer nivel.
  final String? areaSuperiorId;
  final bool activa;
}
