import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuentas_api.dart';

/// El catálogo de la empresa en el orden del árbol. No reintenta solo: un
/// error de la API no se arregla repitiendo la llamada, así que se muestra
/// y la pantalla ofrece reintentar.
final FutureProviderFamily<List<EnArbol<Cuenta>>, String>
catalogoDeCuentasProvider = FutureProvider.autoDispose.family(
  (ref, empresaId) async => ordenarEnArbol(
    await ref.watch(cuentasApiProvider).listar(empresaId),
    clave: (cuenta) => cuenta.codigo,
    superior: (cuenta) => cuenta.codigoSuperior,
  ),
  retry: (_, _) => null,
);
