import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// El fondo de lo elegido: la acción al 10 % (handoff).
const _opacidadElegida = 0.1;
const _relleno = EdgeInsets.symmetric(horizontal: 8);
const _separacion = 6.0;

/// Un gasto o una versión que se elige con un toque: con borde, y con la
/// marca de la acción cuando es el elegido.
class CajaElegible extends StatelessWidget {
  const CajaElegible({
    required this.alto,
    required this.esElegida,
    required this.alTocar,
    required this.piezas,
    super.key,
  });

  final double alto;
  final bool esElegida;
  final VoidCallback alTocar;
  final List<Widget> piezas;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final esquinas = BorderRadius.circular(MedidasMaat.radio);
    return InkWell(
      onTap: alTocar,
      borderRadius: esquinas,
      child: Container(
        height: alto,
        padding: _relleno,
        decoration: BoxDecoration(
          color: esElegida
              ? tokens.accion.withValues(alpha: _opacidadElegida)
              : null,
          border: Border.all(color: esElegida ? tokens.accion : tokens.borde),
          borderRadius: esquinas,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _separacion,
          children: piezas,
        ),
      ),
    );
  }
}
