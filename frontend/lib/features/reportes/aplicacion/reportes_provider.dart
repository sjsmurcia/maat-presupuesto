import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/datos/reportes_api.dart';

/// La ejecución de un área en un mes. Cada área y cada mes son otra
/// consulta; cambiar de naturaleza no pide nada, porque ya vienen todas.
final FutureProviderFamily<EjecucionPorArea, ConsultaDelReporte>
ejecucionPorAreaProvider = FutureProvider.autoDispose.family(
  (ref, consulta) =>
      ref.watch(reportesApiProvider).obtenerLaEjecucion(consulta),
  // Sin reintentos solos: el error se muestra y se reintenta a mano.
  retry: (_, _) => null,
);
