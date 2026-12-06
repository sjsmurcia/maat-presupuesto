import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero_api.dart';

/// El tablero de un mes. Cada mes es otra consulta; cambiar de área no
/// pide nada, porque la respuesta ya trae todas las que el usuario ve.
final FutureProviderFamily<Tablero, ConsultaDelTablero> tableroProvider =
    FutureProvider.autoDispose.family(
      (ref, consulta) => ref.watch(tableroApiProvider).obtener(consulta),
      // Sin reintentos solos: el error se muestra y se reintenta a mano.
      retry: (_, _) => null,
    );
