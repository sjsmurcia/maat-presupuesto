import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// Una acción que, sin [alTocar], se ve atenuada a 0.45 con el cursor
/// bloqueado: nunca se esconde (handoff). Guarda sus colores para que la
/// atenuación sea solo la opacidad.
class AccionAtenuable extends StatelessWidget {
  const AccionAtenuable({
    required this.texto,
    this.alTocar,
    this.icono,
    this.alto,
    this.esSecundaria = false,
    super.key,
  });

  final String texto;
  final VoidCallback? alTocar;
  final IconData? icono;

  /// El alto mínimo del botón; sin él, el del tema.
  final double? alto;

  /// Con borde y sin relleno, como «Descargar la plantilla» al lado de la
  /// acción principal.
  final bool esSecundaria;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final icono = switch (this.icono) {
      final IconData icono => Icon(icono),
      null => null,
    };
    return Opacity(
      opacity: alTocar == null ? MedidasMaat.opacidadDeshabilitado : 1,
      child: esSecundaria
          ? OutlinedButton.icon(
              onPressed: alTocar,
              style: _conBorde(tokens),
              icon: icono,
              label: Text(texto),
            )
          : FilledButton.icon(
              onPressed: alTocar,
              style: _principal(tokens),
              icon: icono,
              label: Text(texto),
            ),
    );
  }

  ButtonStyle _principal(TokensMaat tokens) => FilledButton.styleFrom(
    minimumSize: _tamanoMinimo,
    backgroundColor: tokens.accion,
    foregroundColor: tokens.onAccion,
    disabledBackgroundColor: tokens.accion,
    disabledForegroundColor: tokens.onAccion,
    enabledMouseCursor: SystemMouseCursors.click,
    disabledMouseCursor: SystemMouseCursors.forbidden,
  );

  ButtonStyle _conBorde(TokensMaat tokens) => OutlinedButton.styleFrom(
    minimumSize: _tamanoMinimo,
    backgroundColor: tokens.surface,
    foregroundColor: tokens.texto,
    disabledBackgroundColor: tokens.surface,
    disabledForegroundColor: tokens.texto,
    side: BorderSide(color: tokens.borde),
    enabledMouseCursor: SystemMouseCursors.click,
    disabledMouseCursor: SystemMouseCursors.forbidden,
  );

  Size? get _tamanoMinimo => switch (alto) {
    final double alto => Size(0, alto),
    null => null,
  };
}
