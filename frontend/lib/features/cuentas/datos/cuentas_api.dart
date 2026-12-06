import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';

final cuentasApiProvider = Provider<CuentasApi>(
  (ref) => CuentasApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API del catálogo de cuentas. Un error sube como
/// `ErrorDeApi`, con el mensaje que la pantalla muestra tal cual.
class CuentasApi {
  const CuentasApi(this._cliente);

  final ClienteHttp _cliente;

  /// El catálogo de la empresa, ordenado por código.
  Future<List<Cuenta>> listar(String empresaId) async {
    final respuesta = await _cliente.obtener('/empresas/$empresaId/cuentas');
    return [
      for (final json in respuesta! as List<Object?>)
        Cuenta.desdeJson(json! as Map<String, Object?>),
    ];
  }
}
