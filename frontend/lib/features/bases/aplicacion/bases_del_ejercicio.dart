import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';
import 'package:maat_presupuesto/features/bases/datos/bases_de_reparto_api.dart';

typedef EjercicioDeLaEmpresa = ({String empresaId, int anio});

/// Las bases del ejercicio. No reintenta sola, para que el `ErrorDeApi`
/// llegue a la pantalla con su mensaje.
final FutureProviderFamily<List<BaseDeReparto>, EjercicioDeLaEmpresa>
basesDelEjercicioProvider = FutureProvider.autoDispose.family(
  (ref, ejercicio) => ref
      .watch(basesDeRepartoApiProvider)
      .listarBases(ejercicio.empresaId, ejercicio.anio),
  retry: (_, _) => null,
);

/// Los centros que pueden entrar a una versión nueva, para escribir el
/// valor de cada uno.
final FutureProviderFamily<List<CentroQueRecibe>, String>
centrosQueRecibenProvider = FutureProvider.autoDispose.family(
  (ref, empresaId) =>
      ref.watch(basesDeRepartoApiProvider).listarCentrosQueReciben(empresaId),
  retry: (_, _) => null,
);
