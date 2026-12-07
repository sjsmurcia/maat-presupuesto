/// Lo que se manda para agregar un área a mano (D39): `POST
/// /empresas/{e}/areas`. Las reglas son las de una fila de la plantilla.
class AreaNueva {
  const AreaNueva({
    required this.codigo,
    required this.nombre,
    required this.areaSuperiorId,
  });

  final String codigo;
  final String nombre;

  /// Null en un área de primer nivel.
  final String? areaSuperiorId;

  Map<String, Object?> aJson() => {
    'codigo': codigo,
    'nombre': nombre,
    'area_superior_id': areaSuperiorId,
  };
}
