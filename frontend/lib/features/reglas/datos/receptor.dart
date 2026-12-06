/// Un centro que puede recibir de una regla, para elegirlo en el editor. Lo
/// marca la API con `recibe_de_reglas` (D81 y D86): la pantalla no decide
/// quién recibe.
class Receptor {
  const Receptor({required this.codigo, required this.nombre});

  factory Receptor.desdeJson(Map<String, Object?> json) => Receptor(
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
  );

  final String codigo;
  final String nombre;
}
