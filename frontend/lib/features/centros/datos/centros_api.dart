import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';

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
    for (final json in await _listar(_ruta(empresaId, Arbol.centros)))
      Centro.desdeJson(json),
  ];

  /// Las áreas de la empresa, ordenadas por código.
  Future<List<Area>> listarAreas(String empresaId) async => [
    for (final json in await _listar(_ruta(empresaId, Arbol.areas)))
      Area.desdeJson(json),
  ];

  /// La plantilla de [arbol], con sus columnas fijas y sin filas (D121).
  Future<Uint8List> descargarPlantilla(String empresaId, Arbol arbol) =>
      _cliente.descargar('${_ruta(empresaId, arbol)}/plantilla');

  /// Cuántos agregaría el archivo y todos los errores, sin guardar nada
  /// (D40).
  Future<VistaPreviaDelArbol> verVistaPrevia(
    String empresaId,
    Arbol arbol,
    ArchivoElegido archivo,
  ) async {
    final respuesta = await _cliente.subirArchivo(
      '${_ruta(empresaId, arbol)}/vista-previa',
      nombre: archivo.nombre,
      bytes: archivo.bytes,
    );
    return VistaPreviaDelArbol.desdeJson(
      arbol,
      respuesta! as Map<String, Object?>,
    );
  }

  /// Agrega los del archivo: entra entero o no entra, y los que ya existen
  /// no cambian (D40 y D119). No lee la respuesta: es lo que mostró la
  /// vista previa.
  Future<void> importar(
    String empresaId,
    Arbol arbol,
    ArchivoElegido archivo,
  ) => _cliente.subirArchivo(
    '${_ruta(empresaId, arbol)}/archivo',
    nombre: archivo.nombre,
    bytes: archivo.bytes,
  );

  Future<List<Map<String, Object?>>> _listar(String ruta) async {
    final respuesta = await _cliente.obtener(ruta);
    return (respuesta! as List<Object?>).cast<Map<String, Object?>>();
  }

  String _ruta(String empresaId, Arbol arbol) =>
      '/empresas/$empresaId/${arbol.name}';
}
