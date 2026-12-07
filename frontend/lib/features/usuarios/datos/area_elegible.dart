/// Un área de la empresa que se le puede dar a un usuario de un rol por
/// áreas, como la manda `GET /empresas/{e}/areas` (D131).
class AreaElegible {
  const AreaElegible({
    required this.id,
    required this.codigo,
    required this.nombre,
  });

  factory AreaElegible.desdeJson(Map<String, Object?> json) => AreaElegible(
    id: json['id']! as String,
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
  );

  final String id;
  final String codigo;
  final String nombre;
}
