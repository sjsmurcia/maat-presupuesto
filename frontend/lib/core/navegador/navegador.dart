/// Lo que solo existe en el navegador. Los tests corren sin navegador: ahí
/// cada función hace lo mismo sin él.
library;

export 'package:maat_presupuesto/core/navegador/sin_navegador.dart'
    if (dart.library.js_interop) 'package:maat_presupuesto/core/navegador/con_navegador.dart';
