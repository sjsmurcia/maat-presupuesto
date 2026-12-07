/// Un usuario visto desde su acceso a la empresa, como lo manda `GET
/// /empresas/{e}/usuarios`: el rol, las áreas y si está activo son de ese
/// acceso, no de la persona (D30 y D131).
class Usuario {
  const Usuario({
    required this.id,
    required this.email,
    required this.rolId,
    required this.rol,
    required this.areas,
    required this.activo,
  });

  factory Usuario.desdeJson(Map<String, Object?> json) {
    final rol = json['rol']! as Map<String, Object?>;
    return Usuario(
      id: json['id']! as String,
      email: json['email']! as String,
      rolId: rol['id']! as String,
      rol: rol['nombre']! as String,
      areas: (json['areas'] as List<Object?>?)?.cast<String>(),
      activo: json['activo']! as bool,
    );
  }

  final String id;
  final String email;
  final String rolId;

  /// El nombre del rol, solo para mostrarlo: las pantallas preguntan por
  /// permisos (D30).
  final String rol;

  /// Los ids de las áreas que ve; null quiere decir todas (D52).
  final List<String>? areas;
  final bool activo;
}
