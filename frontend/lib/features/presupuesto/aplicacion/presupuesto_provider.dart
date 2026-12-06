import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:maat_presupuesto/features/presupuesto/datos/presupuesto_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';

/// El ejercicio que muestra la pantalla: de qué empresa y de qué año.
typedef ClaveDelEjercicio = ({String empresaId, int anio});

/// Lo que pinta la pantalla: la vista y el nombre de cada área por su id,
/// porque la vista dice el responsable de cada línea solo por su id.
typedef PresupuestoEnPantalla = ({
  VistaDelPresupuesto vista,
  Map<String, String> areas,
});

/// La vista del ejercicio. Se descarta al salir de la pantalla, para que al
/// volver se lea otra vez lo que cambió. Sin reintentos: un error de la API
/// no se arregla solo, y reintentar dejaba la carga unos 38 s en pantalla.
/// Pide una cosa tras otra: en paralelo, `.wait` envuelve el `ErrorDeApi`.
final FutureProviderFamily<PresupuestoEnPantalla, ClaveDelEjercicio>
presupuestoProvider = FutureProvider.autoDispose
    .family<PresupuestoEnPantalla, ClaveDelEjercicio>((ref, clave) async {
      final api = ref.watch(presupuestoApiProvider);
      final vista = await api.verPresupuesto(
        empresaId: clave.empresaId,
        anio: clave.anio,
      );
      return (vista: vista, areas: await api.nombresDeAreas(clave.empresaId));
    }, retry: (_, _) => null);
