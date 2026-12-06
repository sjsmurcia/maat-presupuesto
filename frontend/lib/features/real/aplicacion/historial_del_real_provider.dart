import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/real/datos/carga_del_real.dart';
import 'package:maat_presupuesto/features/real/datos/real_api.dart';

/// Las cargas del ejercicio actual. Sin reintentos: el rechazo de la API
/// (un 403 sin `real.cargar`, D72) no cambia por volver a pedirlo.
final FutureProvider<List<CargaDelReal>> historialDelRealProvider =
    FutureProvider.autoDispose(
      (ref) {
        final empresa = ref.watch(empresaElegidaProvider)!;
        final ruta = rutaDelReal(empresa.id, empresa.ejercicioActual!);
        return ref.watch(realApiProvider).listarCargas(ruta);
      },
      retry: (_, _) => null,
    );
