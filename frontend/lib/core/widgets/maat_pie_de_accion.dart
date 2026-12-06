import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// La franja de abajo con las acciones de la pantalla. `inicio` va a la
/// izquierda (un resumen, quién aprobó y cuándo) y las acciones a la
/// derecha; si no caben juntos, las acciones bajan a otra línea.
class MaatPieDeAccion extends StatelessWidget {
  const MaatPieDeAccion({required this.acciones, this.inicio, super.key});

  final List<Widget> acciones;
  final Widget? inicio;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    // Ocupa todo el ancho para que `spaceBetween` lleve las acciones a la
    // derecha; sin `inicio`, una pieza vacía ocupa la izquierda.
    return Container(
      width: double.infinity,
      padding: MedidasMaat.pieAccionPadding,
      decoration: BoxDecoration(
        color: tokens.chrome,
        border: Border(top: BorderSide(color: tokens.borde)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: MedidasMaat.pieAccionGap,
        runSpacing: MedidasMaat.pieAccionGap,
        children: [
          inicio ?? const SizedBox.shrink(),
          Wrap(
            spacing: MedidasMaat.pieAccionGap,
            runSpacing: MedidasMaat.pieAccionGap,
            children: acciones,
          ),
        ],
      ),
    );
  }
}
