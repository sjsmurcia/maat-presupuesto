import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/dialogo_de_importar.dart';

/// Baja una plantilla de la API con [descargar] y la guarda en el equipo
/// como [nombre]. Da el rechazo de la API tal cual, o null si se guardó.
Future<String?> guardarLaPlantilla(
  GuardarArchivo guardar, {
  required String nombre,
  required Future<Uint8List> Function() descargar,
}) async {
  try {
    await guardar(nombre, await descargar());
    return null;
  } on ErrorDeApi catch (error) {
    return error.mensaje;
  }
}

/// Elige un archivo de los que lee la API y abre el diálogo de importar con
/// lo que arma [importacionDe]. Da true solo si el archivo entró.
Future<bool> elegirEImportar(
  BuildContext context,
  ElegirArchivo elegir,
  Importacion Function(ArchivoElegido archivo) importacionDe,
) async {
  final archivo = await elegir(extensionesDeLaApi);
  if (archivo == null || !context.mounted) return false;
  return importarConDialogo(context, importacionDe(archivo));
}
