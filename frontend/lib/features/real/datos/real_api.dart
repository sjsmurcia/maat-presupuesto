import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/real/datos/carga_del_real.dart';
import 'package:maat_presupuesto/features/real/datos/vista_previa.dart';

/// Los formatos que lee la API (`backend/archivo_del_real.py`).
const extensionesDelReal = ['csv', 'xlsx'];

/// La ruta del real de un ejercicio, sin `/api`, que es parte de la URL base.
String rutaDelReal(String empresaId, int anio) =>
    '/empresas/$empresaId/ejercicios/$anio/real';

final realApiProvider = Provider<RealApi>(
  (ref) => RealApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de la carga del real. Un rechazo (409, 413, 422) sube
/// como `ErrorDeApi`, con el mensaje que la pantalla muestra tal cual.
class RealApi {
  const RealApi(this._cliente);

  final ClienteHttp _cliente;

  Future<VistaPrevia> verVistaPrevia(
    String ruta,
    ArchivoElegido archivo,
  ) async {
    final json = await _cliente.subirArchivo(
      '$ruta/vista-previa',
      nombre: archivo.nombre,
      bytes: archivo.bytes,
    );
    return VistaPrevia.desdeJson(json! as Map<String, Object?>);
  }

  /// No lee la respuesta: si la API la acepta, entró el archivo entero que
  /// mostró la vista previa (D40).
  Future<void> cargar(String ruta, ArchivoElegido archivo) =>
      _cliente.subirArchivo(
        ruta,
        nombre: archivo.nombre,
        bytes: archivo.bytes,
      );

  /// Las cargas del ejercicio por mes, la vigente primero (D41 y D72).
  Future<List<CargaDelReal>> listarCargas(String ruta) async {
    final json = await _cliente.obtener(ruta);
    return [
      for (final carga in json! as List<Object?>)
        CargaDelReal.desdeJson(carga! as Map<String, Object?>),
    ];
  }
}
