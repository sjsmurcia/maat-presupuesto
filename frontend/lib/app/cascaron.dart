import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/barra_lateral.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// El marco de las pantallas de trabajo: la barra lateral, con la empresa
/// elegida y quién tiene la sesión, a la izquierda y la pantalla del destino
/// a la derecha.
class Cascaron extends ConsumerWidget {
  const Cascaron({required this.ruta, required this.pantalla, super.key});

  final String ruta;
  final Widget pantalla;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: tokens.chrome,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BarraLateral(
            activo: Destino.deRuta(ruta),
            empresa: ref.watch(empresaElegidaProvider),
            correo: ref.watch(sesionProvider)?.correo,
          ),
          VerticalDivider(width: 1, color: tokens.borde),
          Expanded(
            child: ColoredBox(color: tokens.surface, child: pantalla),
          ),
        ],
      ),
    );
  }
}
