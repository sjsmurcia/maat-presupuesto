/// Un permiso que puede llevar un rol, como lo manda `GET
/// /empresas/{e}/permisos` (D30).
class Permiso {
  const Permiso({required this.codigo, required this.nombre});

  factory Permiso.desdeJson(Map<String, Object?> json) => Permiso(
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
  );

  final String codigo;
  final String nombre;
}
