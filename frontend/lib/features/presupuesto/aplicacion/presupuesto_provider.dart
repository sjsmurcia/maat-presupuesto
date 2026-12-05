import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:maat_presupuesto/features/presupuesto/datos/presupuesto_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';

/// El ejercicio que muestra la pantalla: de qué empresa y de qué año.
typedef ClaveDelEjercicio = ({String empresaId, int anio});

/// La vista del ejercicio. Se descarta al salir de la pantalla, para que al
/// volver se lea otra vez lo que cambió.
final FutureProviderFamily<VistaDelPresupuesto, ClaveDelEjercicio>
presupuestoProvider = FutureProvider.autoDispose
    .family<VistaDelPresupuesto, ClaveDelEjercicio>(
      (ref, clave) => ref
          .watch(presupuestoApiProvider)
          .verPresupuesto(empresaId: clave.empresaId, anio: clave.anio),
    );
