/// Lo que se elige de un rol propio, para `POST` y `PATCH
/// /empresas/{e}/roles`. El código va aparte: se escribe al crear el rol y
/// no cambia (MP-1, comentario 10381).
class DefinicionDeRol {
  const DefinicionDeRol({
    required this.nombre,
    required this.porAreas,
    required this.permisos,
  });

  final String nombre;

  /// Si es por áreas, su acceso lleva al menos un área; si no, ninguna, y
  /// ve todas (D131).
  final bool porAreas;
  final Set<String> permisos;

  /// Los permisos van por código, sin importar el orden en que se marcaron.
  Map<String, Object?> aJson() => {
    'nombre': nombre,
    'por_areas': porAreas,
    'permisos': [...permisos]..sort(),
  };
}
