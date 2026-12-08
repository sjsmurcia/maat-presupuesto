import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';

final basesDeRepartoApiProvider = Provider<BasesDeRepartoApi>(
  (ref) => BasesDeRepartoApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de las bases de reparto. Un rechazo sube como
/// `ErrorDeApi`, con el mensaje que la pantalla muestra tal cual.
class BasesDeRepartoApi {
  const BasesDeRepartoApi(this._cliente);

  final ClienteHttp _cliente;

  /// Las bases que el usuario ve (la API las filtra por sus áreas, D87) con
  /// sus versiones del ejercicio [anio].
  Future<List<BaseDeReparto>> listarBases(String empresaId, int anio) async {
    final json = await _cliente.obtener(
      '/empresas/$empresaId/bases',
      parametros: {'anio': '$anio'},
    );
    return [
      for (final base in json! as List<Object?>)
        BaseDeReparto.desdeJson(base! as Map<String, Object?>),
    ];
  }
}
