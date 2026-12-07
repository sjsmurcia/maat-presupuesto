/// Un rol que se le puede dar a un usuario, como lo manda `GET
/// /empresas/{e}/roles`: un juego de permisos (D30).
class Rol {
  const Rol({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.esSistema,
    required this.porAreas,
    required this.permisos,
  });

  factory Rol.desdeJson(Map<String, Object?> json) => Rol(
    id: json['id']! as String,
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
    esSistema: json['es_sistema']! as bool,
    porAreas: json['por_areas']! as bool,
    permisos: (json['permisos']! as List<Object?>).cast<String>().toSet(),
  );

  final String id;
  final String codigo;
  final String nombre;

  /// Los dos de la v1, que no se editan.
  final bool esSistema;

  /// Si es por áreas, su acceso lleva al menos un área; si no, ninguna, y
  /// ve todas (D131).
  final bool porAreas;
  final Set<String> permisos;
}
