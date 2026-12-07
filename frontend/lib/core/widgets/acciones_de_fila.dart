import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// Una fila de tabla con acciones, que se ven tenues hasta que la fila se
/// usa: con el puntero encima o con el foco en una de ellas. Así la tabla
/// se lee sin ruido y las acciones siguen a mano.
class FilaConAcciones extends StatefulWidget {
  const FilaConAcciones({required this.constructor, super.key});

  /// Arma la fila con la opacidad que les toca a sus acciones.
  final Widget Function(double opacidadDeLasAcciones) constructor;

  @override
  State<FilaConAcciones> createState() => _EstadoDeLaFila();
}

class _EstadoDeLaFila extends State<FilaConAcciones> {
  var _tieneElPuntero = false;
  var _tieneElFoco = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _tieneElPuntero = true),
    onExit: (_) => setState(() => _tieneElPuntero = false),
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (tiene) => setState(() => _tieneElFoco = tiene),
      child: widget.constructor(
        _tieneElPuntero || _tieneElFoco
            ? 1
            : MedidasMaat.opacidadAccionesDeFila,
      ),
    ),
  );
}

/// Un botón de ícono de las acciones de una fila, con su [ayuda] como
/// nombre. Sin [alTocar] se ve atenuado y no hace nada: nunca se esconde.
class BotonDeFila extends StatelessWidget {
  const BotonDeFila({
    required this.icono,
    required this.ayuda,
    required this.alTocar,
    super.key,
  });

  final IconData icono;
  final String ayuda;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final tenue = context.tokens.tenue;
    return Opacity(
      opacity: alTocar == null ? MedidasMaat.opacidadDeshabilitado : 1,
      child: IconButton(
        onPressed: alTocar,
        tooltip: ayuda,
        icon: Icon(icono),
        iconSize: MedidasMaat.iconoDeFila,
        color: tenue,
        disabledColor: tenue,
        padding: EdgeInsets.zero,
        // Sin esto, Material le pone 48 px de área táctil y no cabe en la fila.
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        constraints: const BoxConstraints.tightFor(
          width: MedidasMaat.botonDeFila,
          height: MedidasMaat.botonDeFila,
        ),
      ),
    );
  }
}
