import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// La acción principal que, sin [alTocar], se ve atenuada a 0.45 con el
/// cursor bloqueado: nunca se esconde (handoff). Guarda sus colores para
/// que la atenuación sea solo la opacidad.
class AccionAtenuable extends StatelessWidget {
  const AccionAtenuable({
    required this.texto,
    this.alTocar,
    this.icono,
    this.alto,
    super.key,
  });

  final String texto;
  final VoidCallback? alTocar;
  final IconData? icono;

  /// El alto mínimo del botón; sin él, el del tema.
  final double? alto;

  @override
  Widget build(BuildContext context) {
    final icono = this.icono;
    return Opacity(
      opacity: alTocar == null ? MedidasMaat.opacidadDeshabilitado : 1,
      child: icono == null
          ? FilledButton(
              onPressed: alTocar,
              style: _estilo(context.tokens),
              child: Text(texto),
            )
          : FilledButton.icon(
              onPressed: alTocar,
              style: _estilo(context.tokens),
              icon: Icon(icono),
              label: Text(texto),
            ),
    );
  }

  ButtonStyle _estilo(TokensMaat tokens) => FilledButton.styleFrom(
    minimumSize: switch (alto) {
      final double alto => Size(0, alto),
      null => null,
    },
    backgroundColor: tokens.accion,
    foregroundColor: tokens.onAccion,
    disabledBackgroundColor: tokens.accion,
    disabledForegroundColor: tokens.onAccion,
    enabledMouseCursor: SystemMouseCursors.click,
    disabledMouseCursor: SystemMouseCursors.forbidden,
  );
}
