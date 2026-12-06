import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';

/// Lo que agregaría un archivo al catálogo, sin guardar nada (D40): cuántas
/// cuentas, cuántas de ellas son de detalle y los errores de cada fila.
class VistaPreviaDeCuentas {
  const VistaPreviaDeCuentas({
    required this.cuentas,
    required this.deDetalle,
    required this.errores,
  });

  /// La API manda las cuentas que entrarían; la pantalla solo las cuenta.
  factory VistaPreviaDeCuentas.desdeJson(Map<String, Object?> json) {
    final cuentas = (json['cuentas']! as List<Object?>)
        .cast<Map<String, Object?>>();
    return VistaPreviaDeCuentas(
      cuentas: cuentas.length,
      deDetalle: cuentas.where((cuenta) => cuenta['es_detalle'] == true).length,
      errores: [
        for (final error in json['errores']! as List<Object?>)
          ErrorDeFila.desdeJson(error! as Map<String, Object?>),
      ],
    );
  }

  final int cuentas;
  final int deDetalle;
  final List<ErrorDeFila> errores;
}
