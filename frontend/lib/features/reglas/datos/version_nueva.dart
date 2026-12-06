import 'package:maat_presupuesto/features/reglas/datos/regla.dart';

/// Una versión nueva de la regla de un genérico y una cuenta, para
/// `POST …/reglas` (D79). Los montos y los porcentajes van como se
/// escribieron: los valida la API con `validar_regla`, no la pantalla.
class VersionNueva {
  const VersionNueva({
    required this.generico,
    required this.cuenta,
    required this.mesDesde,
    required this.fijos,
    required this.pedazos,
  });

  final String generico;
  final String cuenta;
  final int mesDesde;
  final List<({String centro, String monto})> fijos;
  final List<Pedazo> pedazos;

  Map<String, Object?> aJson() => {
    'generico': generico,
    'cuenta': cuenta,
    'mes_desde': mesDesde,
    'fijos': [
      for (final fijo in fijos) {'centro': fijo.centro, 'monto': fijo.monto},
    ],
    'pedazos': [for (final pedazo in pedazos) _pedazoAJson(pedazo)],
  };
}

/// Entero a un centro, o por una base con toda la base o sus destinos (D80).
Map<String, Object?> _pedazoAJson(Pedazo pedazo) => pedazo.centro != null
    ? {'porcentaje': pedazo.porcentaje, 'centro': pedazo.centro}
    : {
        'porcentaje': pedazo.porcentaje,
        'base_id': pedazo.baseId,
        'toda_la_base': pedazo.todaLaBase,
        'destinos': pedazo.destinos,
      };
