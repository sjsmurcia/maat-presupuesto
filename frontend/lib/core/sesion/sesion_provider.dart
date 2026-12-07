import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/navegador/memoria_de_la_pestana.dart';
import 'package:maat_presupuesto/core/navegador/navegador.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';

final sesionProvider = NotifierProvider<SesionNotifier, Sesion?>(
  SesionNotifier.new,
);

/// La empresa en la que se trabaja, o null antes de elegirla. Las pantallas
/// leen de aquí el `id` de cada ruta, el ejercicio, el mes y los permisos.
final empresaElegidaProvider = Provider<EmpresaElegida?>(
  (ref) => ref.watch(sesionProvider)?.empresa,
);

/// Lo que la pestaña recuerda al recargar (D129).
final memoriaDeLaPestanaProvider = Provider<MemoriaDeLaPestana>(
  (ref) => crearMemoriaDeLaPestana(),
);

/// La sesión de toda la app: la leen la barra y todas las pantallas.
class SesionNotifier extends Notifier<Sesion?> {
  @override
  Sesion? build() => null;

  void iniciar({required String token, required String correo}) {
    state = Sesion(token: token, correo: correo);
  }

  /// La pestaña recuerda la empresa para volver a ella al recargar (D129).
  void elegirEmpresa(EmpresaElegida empresa) {
    final sesion = state;
    if (sesion == null) return;
    state = sesion.conEmpresa(empresa);
    ref.read(memoriaDeLaPestanaProvider).guardarEmpresa(empresa.id);
  }

  /// El token nuevo del refresco (D54): se sigue en la misma empresa.
  void renovarToken(String token) {
    state = state?.conToken(token);
  }

  void cerrar() {
    state = null;
    ref.read(memoriaDeLaPestanaProvider).guardarEmpresa(null);
  }
}
