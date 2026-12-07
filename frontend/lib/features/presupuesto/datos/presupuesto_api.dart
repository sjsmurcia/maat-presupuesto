import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_previa_de_lineas.dart';

typedef _Json = Map<String, Object?>;

final presupuestoApiProvider = Provider<PresupuestoApi>(
  (ref) => PresupuestoApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API del presupuesto. Un error sube como `ErrorDeApi`, sin
/// tocarlo, para que la pantalla muestre su mensaje tal cual.
class PresupuestoApi {
  const PresupuestoApi(this._cliente);

  final ClienteHttp _cliente;

  /// Las líneas del ejercicio que el usuario puede ver: un responsable de
  /// área recibe solo las de sus áreas, y eso lo filtra la API (D52).
  Future<List<LineaDeDetalle>> listarLineas({
    required String empresaId,
    required int anio,
  }) async {
    final respuesta = await _cliente.obtener(_lineas(empresaId, anio));
    return (respuesta! as List<Object?>)
        .map((json) => LineaDeDetalle.desdeJson(json! as Map<String, Object?>))
        .toList();
  }

  /// La vista con las líneas, los subtotales y el año anterior, ya
  /// filtrados por las áreas del usuario (D52 y D67).
  Future<VistaDelPresupuesto> verPresupuesto({
    required String empresaId,
    required int anio,
  }) async {
    final respuesta = await _cliente.obtener(
      '/empresas/$empresaId/ejercicios/$anio/presupuesto',
    );
    return VistaDelPresupuesto.desdeJson(respuesta! as Map<String, Object?>);
  }

  /// El nombre de cada área por su id: la vista dice el responsable de una
  /// línea solo por su id. Leer el catálogo solo pide acceso (D52).
  Future<Map<String, String>> nombresDeAreas(String empresaId) async {
    final respuesta = await _cliente.obtener('/empresas/$empresaId/areas');
    return {
      for (final area in (respuesta! as List<Object?>).cast<_Json>())
        area['id']! as String: area['nombre']! as String,
    };
  }

  /// La plantilla del borrador, con las líneas del año anterior aprobado de
  /// las áreas del usuario (D36 y D67).
  Future<Uint8List> descargarPlantilla({
    required String empresaId,
    required int anio,
  }) => _cliente.descargar('${_lineas(empresaId, anio)}/plantilla');

  /// Cuántas líneas agregaría el archivo, su total y todos los errores, sin
  /// guardar nada (D40).
  Future<VistaPreviaDeLineas> verVistaPreviaDeLineas({
    required String empresaId,
    required int anio,
    required ArchivoElegido archivo,
  }) async {
    final respuesta = await _cliente.subirArchivo(
      '${_lineas(empresaId, anio)}/vista-previa',
      nombre: archivo.nombre,
      bytes: archivo.bytes,
    );
    return VistaPreviaDeLineas.desdeJson(respuesta! as _Json);
  }

  /// Agrega las líneas del archivo al borrador: entra entero o no entra
  /// (D40). No lee la respuesta: es lo que mostró la vista previa.
  Future<void> importarLineas({
    required String empresaId,
    required int anio,
    required ArchivoElegido archivo,
  }) => _cliente.subirArchivo(
    '${_lineas(empresaId, anio)}/archivo',
    nombre: archivo.nombre,
    bytes: archivo.bytes,
  );

  String _lineas(String empresaId, int anio) =>
      '/empresas/$empresaId/ejercicios/$anio/lineas';
}
