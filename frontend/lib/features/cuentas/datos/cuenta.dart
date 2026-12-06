/// Una cuenta del catálogo, como la manda `GET /empresas/{e}/cuentas`. Si
/// recibe presupuesto lo decide la API (D34): la pantalla no lo calcula.
class Cuenta {
  const Cuenta({
    required this.codigo,
    required this.nombre,
    required this.codigoSuperior,
    required this.naturaleza,
    required this.esDetalle,
    required this.activa,
    required this.recibePresupuesto,
  });

  factory Cuenta.desdeJson(Map<String, Object?> json) => Cuenta(
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
    codigoSuperior: json['codigo_superior'] as String?,
    naturaleza: json['naturaleza']! as String,
    esDetalle: json['es_detalle']! as bool,
    activa: json['activa']! as bool,
    recibePresupuesto: json['recibe_presupuesto']! as bool,
  );

  final String codigo;
  final String nombre;

  /// Null en una cuenta de primer nivel.
  final String? codigoSuperior;

  /// ACTIVO, PASIVO, PATRIMONIO, INGRESO, COSTO o GASTO.
  final String naturaleza;
  final bool esDetalle;
  final bool activa;
  final bool recibePresupuesto;
}
