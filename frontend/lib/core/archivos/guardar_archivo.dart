import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// El puerto para guardar un archivo en el equipo, como una plantilla que
/// se descargó. La pantalla no sabe cómo se guarda, y un test pone una
/// función falsa.
typedef GuardarArchivo = Future<void> Function(String nombre, Uint8List bytes);

/// Con `file_picker`: en la web, el navegador lo baja a su carpeta de
/// descargas.
Future<void> guardarArchivoEnElSistema(String nombre, Uint8List bytes) =>
    FilePicker.saveFile(fileName: nombre, bytes: bytes);

final guardarArchivoProvider = Provider<GuardarArchivo>(
  (ref) => guardarArchivoEnElSistema,
);
