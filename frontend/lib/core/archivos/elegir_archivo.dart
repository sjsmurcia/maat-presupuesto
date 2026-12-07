import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Los formatos que lee la API en todas sus importaciones: el real, el
/// presupuesto y los catálogos (`leer_filas`, en
/// `backend/archivo_del_real.py`).
const extensionesDeLaApi = ['csv', 'xlsx'];

/// Un archivo que eligió el usuario: su nombre y su contenido.
typedef ArchivoElegido = ({String nombre, Uint8List bytes});

/// El puerto para elegir un archivo del equipo con una de las
/// [extensiones]; null si el usuario cierra el diálogo sin elegir. La
/// pantalla no sabe qué diálogo se abre, y un test pone una función falsa.
typedef ElegirArchivo =
    Future<ArchivoElegido?> Function(List<String> extensiones);

/// El diálogo de archivos del navegador, con `file_picker`.
Future<ArchivoElegido?> elegirArchivoDelSistema(
  List<String> extensiones,
) async {
  final archivo = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: extensiones,
  );
  if (archivo == null) return null;
  return (nombre: archivo.name, bytes: await archivo.readAsBytes());
}

final elegirArchivoProvider = Provider<ElegirArchivo>(
  (ref) => elegirArchivoDelSistema,
);
