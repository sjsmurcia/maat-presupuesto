import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';

final centrosApiProvider = Provider<CentrosApi>(
  (ref) => CentrosApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de centros y de áreas. Un error sube como `ErrorDeApi`,
/// con el mensaje que la pantalla muestra tal cual.
class CentrosApi {
  const CentrosApi(this._cliente);

  final ClienteHttp _cliente;

  /// Los centros de la empresa, ordenados por código.
  Future<List<Centro>> listarCentros(String empresaId) async => [
    for (final json in await _listar('/empresas/$empresaId/centros'))
      Centro.desdeJson(json),
  ];

  /// Las áreas de la empresa, ordenadas por código.
  Future<List<Area>> listarAreas(String empresaId) async => [
    for (final json in await _listar('/empresas/$empresaId/areas'))
      Area.desdeJson(json),
  ];

  Future<List<Map<String, Object?>>> _listar(String ruta) async {
    final respuesta = await _cliente.obtener(ruta);
    return (respuesta! as List<Object?>).cast<Map<String, Object?>>();
  }
}
