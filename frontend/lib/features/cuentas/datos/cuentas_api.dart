import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/datos/vista_previa_de_cuentas.dart';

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
    final respuesta = await _cliente.obtener(_cuentas(empresaId));
    return [
      for (final json in respuesta! as List<Object?>)
        Cuenta.desdeJson(json! as Map<String, Object?>),
    ];
  }

  /// La plantilla del catálogo, con sus columnas y sin filas (D39).
  Future<Uint8List> descargarPlantilla(String empresaId) =>
      _cliente.descargar('${_cuentas(empresaId)}/plantilla');

  /// Cuántas cuentas agregaría el archivo y todos los errores, sin guardar
  /// nada (D40).
  Future<VistaPreviaDeCuentas> verVistaPrevia(
    String empresaId,
    ArchivoElegido archivo,
  ) async {
    final respuesta = await _cliente.subirArchivo(
      '${_cuentas(empresaId)}/vista-previa',
      nombre: archivo.nombre,
      bytes: archivo.bytes,
    );
    return VistaPreviaDeCuentas.desdeJson(
      respuesta! as Map<String, Object?>,
    );
  }

  /// Agrega las cuentas del archivo: entra entero o no entra, y las que ya
  /// existen no cambian (D40 y D119). No lee la respuesta: es lo que mostró
  /// la vista previa.
  Future<void> importar(String empresaId, ArchivoElegido archivo) =>
      _cliente.subirArchivo(
        '${_cuentas(empresaId)}/archivo',
        nombre: archivo.nombre,
        bytes: archivo.bytes,
      );

  String _cuentas(String empresaId) => '/empresas/$empresaId/cuentas';
}
