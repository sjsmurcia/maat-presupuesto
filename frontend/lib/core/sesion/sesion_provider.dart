import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';

final sesionProvider = NotifierProvider<SesionNotifier, Sesion?>(
  SesionNotifier.new,
);

/// La empresa en la que se trabaja, o null antes de elegirla. Las pantallas
/// leen de aquí el `id` de cada ruta, el ejercicio, el mes y los permisos.
final empresaElegidaProvider = Provider<EmpresaElegida?>(
  (ref) => ref.watch(sesionProvider)?.empresa,
);

/// La sesión de toda la app: la leen la barra y todas las pantallas.
class SesionNotifier extends Notifier<Sesion?> {
  @override
  Sesion? build() => null;

  void iniciar({required String token, required String correo}) {
    state = Sesion(token: token, correo: correo);
  }

  void elegirEmpresa(EmpresaElegida empresa) {
    state = state?.conEmpresa(empresa);
  }

  /// El token nuevo del refresco (D54): se sigue en la misma empresa.
  void renovarToken(String token) {
    state = state?.conToken(token);
  }

  void cerrar() {
    state = null;
  }
}
