/// Una carga del real en el historial del ejercicio. La vigente es el real
/// de su mes; la que otro archivo reemplazó queda con sus líneas (D41).
class CargaDelReal {
  const CargaDelReal({
    required this.mes,
    required this.archivo,
    required this.subidoPor,
    required this.subidoEn,
    required this.movimientos,
    required this.esVigente,
  });

  factory CargaDelReal.desdeJson(Map<String, Object?> json) => CargaDelReal(
    mes: json['mes']! as int,
    archivo: json['archivo']! as String,
    subidoPor: json['subido_por'] as String?,
    subidoEn: DateTime.parse(json['subido_en']! as String),
    movimientos: json['movimientos']! as int,
    esVigente: json['vigente']! as bool,
  );

  final int mes;
  final String archivo;

  /// El correo de quien la subió; la API lo manda como opcional.
  final String? subidoPor;
  final DateTime subidoEn;
  final int movimientos;
  final bool esVigente;
}
