import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/acceso_api.dart';

/// Al arrancar, antes de mostrar nada (D54): renueva la sesión con la cookie
/// y vuelve a la empresa que la pestaña tenía elegida (D129).
final retomarSesionProvider = FutureProvider<void>((ref) async {
  final acceso = ref.read(accesoApiProvider);
  final renovada = await acceso.renovarSesion();
  if (renovada == null) return;
  ref
      .read(sesionProvider.notifier)
      .iniciar(token: renovada.token, correo: renovada.correo);
  final id = ref.read(memoriaDeLaPestanaProvider).leerEmpresa();
  if (id == null) return;
  // Si la empresa ya no es del usuario, la pestaña se queda sin empresa y la
  // app la pregunta.
  final empresas = await acceso.listarEmpresas();
  final fila = empresas.where((fila) => fila.empresa.id == id).firstOrNull;
  if (fila != null) {
    ref.read(sesionProvider.notifier).elegirEmpresa(fila.empresa);
  }
});
