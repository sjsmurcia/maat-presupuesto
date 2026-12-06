import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:maat_presupuesto/features/presupuesto/datos/ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';

/// Los ajustes del ejercicio, en el orden en que se registraron. Un fallo
/// se ve enseguida, sin reintentos que lo demoren.
final FutureProviderFamily<List<Ajuste>, EjercicioDeLosAjustes>
ajustesProvider = FutureProvider.autoDispose
    .family<List<Ajuste>, EjercicioDeLosAjustes>(
      (ref, ejercicio) => ref.watch(ajustesApiProvider).listar(ejercicio),
      retry: (_, _) => null,
    );
