/// Una cuenta que se agrega a mano, para `POST /empresas/{e}/cuentas`. La
/// API le pasa las mismas reglas que a una fila de la plantilla (D122): la
/// pantalla no las repite.
class CuentaNueva {
  const CuentaNueva({
    required this.codigo,
    required this.nombre,
    required this.codigoSuperior,
    required this.naturaleza,
    required this.esDetalle,
  });

  final String codigo;
  final String nombre;

  /// Null para una cuenta de primer nivel.
  final String? codigoSuperior;
  final String naturaleza;
  final bool esDetalle;

  Map<String, Object?> aJson() => {
    'codigo': codigo,
    'nombre': nombre,
    'codigo_superior': codigoSuperior,
    'naturaleza': naturaleza,
    'es_detalle': esDetalle,
  };
}
