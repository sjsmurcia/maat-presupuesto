import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/cierre/datos/foto_del_cierre.dart';

final cierreApiProvider = Provider<CierreApi>(
  (ref) => CierreApi(ref.watch(clienteHttpProvider)),
);

/// La ruta del cierre de un mes: el GET da su foto y el POST lo cierra.
String rutaDelCierre(String empresa, int anio, int mes) =>
    '/empresas/$empresa/ejercicios/$anio/meses/$mes/cierre';

/// Habla con la API del cierre. Un error sube como `ErrorDeApi`, con el
/// mensaje que la pantalla muestra tal cual.
class CierreApi {
  const CierreApi(this._cliente);

  final ClienteHttp _cliente;

  Future<FotoDelCierre> verFoto(String empresa, int anio, int mes) async {
    final json = await _cliente.obtener(rutaDelCierre(empresa, anio, mes));
    return FotoDelCierre.desdeJson(json! as Map<String, Object?>);
  }

  /// Cierra el mes abierto y la API guarda su foto, que ya no cambia (D21).
  /// Un rechazo llega como un 409 con su motivo (D46, D95 y D96).
  Future<void> cerrar(String empresa, int anio, int mes) async {
    await _cliente.enviar(rutaDelCierre(empresa, anio, mes));
  }

  /// El nombre de cada área por su id, porque la foto trae solo el id.
  Future<Map<String, String>> verNombresDeAreas(String empresa) async {
    final json = await _cliente.obtener('/empresas/$empresa/areas');
    final areas = (json! as List<Object?>).cast<Map<String, Object?>>();
    return {
      for (final area in areas)
        area['id']! as String: area['nombre']! as String,
    };
  }
}
