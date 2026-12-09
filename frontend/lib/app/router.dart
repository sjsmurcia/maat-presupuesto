import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/app/cascaron.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/pantalla_empresa.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/pantalla_login.dart';
import 'package:maat_presupuesto/features/bases/presentacion/pantalla_bases.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/pantalla_cierre.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/pantalla_cuentas.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';
import 'package:maat_presupuesto/features/real/presentacion/pantalla_real.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/pantalla_reglas.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/pantalla_reportes.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/pantalla_tablero.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/pantalla_roles.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/pantalla_usuarios.dart';

/// La pantalla de cada destino de la barra lateral.
const _pantallas = <Destino, Widget>{
  Destino.tablero: PantallaTablero(),
  Destino.reportes: PantallaReportes(),
  Destino.presupuesto: PantallaPresupuesto(),
  Destino.real: PantallaReal(),
  Destino.cierre: PantallaCierre(),
  Destino.cuentas: PantallaCuentas(),
  Destino.centros: PantallaCentros(),
  Destino.reglas: PantallaReglas(),
  Destino.bases: PantallaBases(),
  Destino.usuarios: PantallaUsuarios(),
  Destino.roles: PantallaRoles(),
};

/// El router de la app sigue a la sesión: cuando empieza o termina, vuelve a
/// mirar a dónde va cada ruta.
final routerProvider = Provider<GoRouter>((ref) {
  final haySesion = ValueNotifier(ref.read(sesionProvider) != null);
  ref
    ..listen(
      sesionProvider.select((sesion) => sesion != null),
      (_, hay) => haySesion.value = hay,
    )
    ..onDispose(haySesion.dispose);
  return crearRouter(haySesion: haySesion);
});

/// Sin sesión solo se ve el login; con sesión, el login ya no hace falta y
/// se sigue a elegir la empresa.
String? redirigirPorSesion(String ruta, {required bool haySesion}) =>
    switch ((haySesion, ruta == '/login')) {
      (false, false) => '/login',
      (true, true) => '/empresa',
      _ => null,
    };

/// El login y la elección de empresa van solos; las demás pantallas van
/// dentro del cascarón, con la barra lateral. Sin `haySesion`, como en los
/// tests de una pantalla, no se redirige.
GoRouter crearRouter({
  String inicio = '/login',
  ValueListenable<bool>? haySesion,
}) {
  return GoRouter(
    initialLocation: inicio,
    refreshListenable: haySesion,
    redirect: haySesion == null
        ? null
        : (_, estado) => redirigirPorSesion(
            estado.matchedLocation,
            haySesion: haySesion.value,
          ),
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const PantallaLogin()),
      GoRoute(path: '/empresa', builder: (_, _) => const PantallaEmpresa()),
      ShellRoute(
        builder: (_, estado, pantalla) =>
            Cascaron(ruta: estado.uri.path, pantalla: pantalla),
        routes: [
          for (final destino in Destino.values)
            GoRoute(
              path: destino.ruta,
              builder: (_, _) => _pantallas[destino]!,
            ),
        ],
      ),
    ],
  );
}
