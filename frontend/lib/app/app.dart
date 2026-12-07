import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/router.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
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
      builder: (_, pantalla) => retomando ? const _Retomando() : pantalla!,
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
