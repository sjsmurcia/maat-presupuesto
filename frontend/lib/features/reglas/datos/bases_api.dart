import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/reglas/datos/base_de_reparto.dart';
import 'package:maat_presupuesto/features/reglas/datos/leer_lista.dart';

final basesApiProvider = Provider<BasesApi>(
  (ref) => BasesApi(ref.watch(clienteHttpProvider)),
);

String rutaDeLasBases(String empresaId) => '/empresas/$empresaId/bases';

/// Habla con la API de las bases de reparto. Un error sube como
/// `ErrorDeApi`, con el mensaje que la pantalla muestra tal cual.
class BasesApi {
  const BasesApi(this._cliente);

  final ClienteHttp _cliente;

  /// Las bases de la empresa con sus versiones del ejercicio [anio].
  Future<List<BaseDeReparto>> listarBases(String empresaId, int anio) async {
    final json = await _cliente.obtener(
      rutaDeLasBases(empresaId),
      parametros: {'anio': '$anio'},
    );
    return leerLista(json, BaseDeReparto.desdeJson);
  }
}
