/// Una base de reparto (D44): una lista de valores por destino con el
/// nombre que le pone la empresa. El sistema no sabe qué representan.
class BaseDeReparto {
  const BaseDeReparto({required this.id, required this.nombre});

  factory BaseDeReparto.desdeJson(Map<String, Object?> json) => BaseDeReparto(
    id: json['id']! as String,
    nombre: json['nombre']! as String,
  );

  final String id;
  final String nombre;
}
