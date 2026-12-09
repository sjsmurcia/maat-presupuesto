/// Un permiso que puede llevar un rol, como lo manda `GET
/// /empresas/{e}/permisos` (D30).
class Permiso {
  const Permiso({
    required this.codigo,
    required this.nombre,
    this.esSoloDelSistema = false,
  });

  /// Sin `es_solo_del_sistema`, una API de antes de la D135: lo lleva
  /// cualquier rol.
  factory Permiso.desdeJson(Map<String, Object?> json) => Permiso(
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
    esSoloDelSistema: json['es_solo_del_sistema'] as bool? ?? false,
  );

  final String codigo;
  final String nombre;

  /// Lo lleva solo un rol del sistema, como `empresas.crear` el
  /// Administrador (D135): un rol propio no lo ofrece.
  final bool esSoloDelSistema;
}
