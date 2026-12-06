import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// La acción principal que, sin [alTocar], se ve atenuada a 0.45 con el
/// cursor bloqueado: nunca se esconde (handoff). Guarda sus colores para
/// que la atenuación sea solo la opacidad.
class AccionAtenuable extends StatelessWidget {
  const AccionAtenuable({required this.texto, this.alTocar, super.key});

  final String texto;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final estaActiva = alTocar != null;
    return Opacity(
      opacity: estaActiva ? 1 : MedidasMaat.opacidadDeshabilitado,
      child: FilledButton(
        onPressed: alTocar,
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(tokens.accion),
          foregroundColor: WidgetStatePropertyAll(tokens.onAccion),
          mouseCursor: WidgetStatePropertyAll(
            estaActiva
                ? SystemMouseCursors.click
                : SystemMouseCursors.forbidden,
          ),
        ),
        child: Text(texto),
      ),
    );
  }
}
