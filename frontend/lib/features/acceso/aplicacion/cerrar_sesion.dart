import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/acceso_api.dart';

/// La salida de la sesión, la misma desde la pantalla de empresas y desde la
/// barra. Lo local se limpia aunque la API falle (D54): un refresco que no se
/// revocó vence solo. El router, que sigue a la sesión, lleva al login.
final cerrarSesionProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    try {
      await ref.read(accesoApiProvider).cerrarSesion();
    } on Exception {
      // Se sale igual.
    }
    ref.read(sesionProvider.notifier).cerrar();
  },
);
