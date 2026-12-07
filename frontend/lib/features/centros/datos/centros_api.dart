import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/area_nueva.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/datos_del_centro.dart';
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

  /// Agrega un centro a mano (D39), con las reglas de una fila de la
  /// plantilla: si no las cumple, la API responde un 422 que dice por qué.
  Future<void> agregarCentro(
    String empresaId,
    String codigo,
    DatosDelCentro datos,
  ) => _cliente.enviar(
    _ruta(empresaId, Arbol.centros),
    cuerpo: {'codigo': codigo, ...datos.aJson()},
  );

  /// Cambia el nombre, el superior, el tipo o el área de un centro, nunca su
  /// código (D125). Si el cambio no cabe, la API responde un 422 que dice
  /// por qué.
  Future<void> cambiarCentro(
    String empresaId,
    String codigo,
    DatosDelCentro datos,
  ) => _cliente.actualizar(_centro(empresaId, codigo), cuerpo: datos.aJson());

  /// Lo inactiva sin borrarlo (D39). Si una regla vigente o una línea lo
  /// usa, o tiene centros activos debajo, la API responde un 409 que los
  /// nombra (D123 y D124).
  Future<void> inactivarCentro(String empresaId, String codigo) =>
      _cliente.enviar('${_centro(empresaId, codigo)}/inactivar');

  /// Agrega un área a mano (D39), con las reglas de una fila de la
  /// plantilla: si no las cumple, la API responde un 422 que dice por qué.
  Future<void> agregarArea(String empresaId, AreaNueva area) =>
      _cliente.enviar(_ruta(empresaId, Arbol.areas), cuerpo: area.aJson());

  /// El área cambia de nombre; su código no (D49).
  Future<void> renombrarArea(
    String empresaId,
    String areaId, {
    required String nombre,
  }) => _cliente.actualizar(
    '${_ruta(empresaId, Arbol.areas)}/$areaId',
    cuerpo: {'nombre': nombre},
  );

  /// La inactiva sin borrarla: sus líneas se quedan (D58). Con centros o
  /// sub-áreas activos, la API responde un 409 que los nombra (D123).
  Future<void> inactivarArea(String empresaId, String areaId) =>
      _cliente.enviar('${_ruta(empresaId, Arbol.areas)}/$areaId/inactivar');

  Future<List<Map<String, Object?>>> _listar(String ruta) async {
    final respuesta = await _cliente.obtener(ruta);
    return (respuesta! as List<Object?>).cast<Map<String, Object?>>();
  }

  String _ruta(String empresaId, Arbol arbol) =>
      '/empresas/$empresaId/${arbol.name}';

  String _centro(String empresaId, String codigo) =>
      '${_ruta(empresaId, Arbol.centros)}/${Uri.encodeComponent(codigo)}';
}
