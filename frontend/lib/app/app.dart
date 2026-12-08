import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/router.dart';
import 'package:maat_presupuesto/core/navegador/hay_red.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/retomar_sesion.dart';

class AppMaatPresupuesto extends ConsumerWidget {
  const AppMaatPresupuesto({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final retomando = ref.watch(retomarSesionProvider).isLoading;
    return MaterialApp.router(
      title: 'Maat Presupuesto',
      debugShowCheckedModeBanner: false,
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      darkTheme: temaMaat(TokensMaat.oscuro, Brightness.dark),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      // Mientras se retoma la sesión, el router no está montado: ninguna
      // pantalla se abre ni llama a la API sin saber si hay sesión (D54).
      builder: (_, pantalla) => _ConAvisoSinRed(
        pantalla: retomando ? const _Retomando() : pantalla!,
      ),
    );
  }
}

/// La app abre sin red con lo que guardó el service worker, y arriba avisa
/// que sin red no hay datos: la API no se guarda en el navegador (D134).
class _ConAvisoSinRed extends ConsumerWidget {
  const _ConAvisoSinRed({required this.pantalla});

  final Widget pantalla;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hayRed = ref.watch(hayRedProvider).value ?? true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hayRed) const _AvisoSinRed(),
        Expanded(child: pantalla),
      ],
    );
  }
}

class _AvisoSinRed extends StatelessWidget {
  const _AvisoSinRed();

  @override
  Widget build(BuildContext context) {
    // Encima del router no hay Scaffold: el Material le da al texto su estilo.
    return Material(
      color: context.tokens.chrome,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Semantics(
          liveRegion: true,
          child: const MaatBanner(
            tono: TonoDeBanner.advertencia,
            titulo: 'Sin conexión',
            mensaje: 'Para consultar o guardar hace falta la red.',
          ),
        ),
      ),
    );
  }
}

/// El fondo de la app con la barra de progreso, mientras llega el refresco.
class _Retomando extends StatelessWidget {
  const _Retomando();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.tokens.chrome,
      child: const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    );
  }
}
