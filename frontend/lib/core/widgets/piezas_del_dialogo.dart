import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';

const _separacion = 12.0;
const _separacionRotulo = 4.0;
const _relleno = EdgeInsets.symmetric(horizontal: 10);
const _esquinas = BorderRadius.all(Radius.circular(MedidasMaat.radio));

/// Abre [dialogo] sobre el velo de Maat y da lo que devuelva al cerrarse;
/// Esc y el velo lo cierran sin respuesta.
Future<T?> abrirDialogo<T>(BuildContext context, Widget dialogo) {
  final velo = context.tokens.velo;
  return showDialog<T>(
    context: context,
    barrierColor: velo.withValues(alpha: MedidasMaat.opacidadVelo),
    builder: (_) => dialogo,
  );
}

/// Un diálogo con su ancho, su relleno y sus piezas una debajo de otra.
class MarcoDelDialogo extends StatelessWidget {
  const MarcoDelDialogo({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: context.tokens.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: MedidasMaat.dialogoMaximo),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(MedidasMaat.dialogoPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _separacion,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// Un campo de un diálogo: su rótulo en versalitas y, debajo, el control.
class CampoDelDialogo extends StatelessWidget {
  const CampoDelDialogo({required this.rotulo, required this.child, super.key});

  final String rotulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacionRotulo,
      children: [
        Text(
          rotulo.toUpperCase(),
          style: TipografiaMaat.encabezado.copyWith(
            color: context.tokens.tenue,
          ),
        ),
        child,
      ],
    );
  }
}

/// El borde de un texto que se escribe en un diálogo, con el alto de sus
/// campos. Sin `isDense`: con él, el recuadro se ajusta al texto y no al alto.
InputDecoration decoracionDelDialogo(BuildContext context) {
  final tokens = context.tokens;
  return InputDecoration(
    filled: true,
    fillColor: tokens.surface,
    constraints: const BoxConstraints.tightFor(
      height: MedidasMaat.campoDialogo,
    ),
    contentPadding: _relleno,
    enabledBorder: OutlineInputBorder(
      borderRadius: _esquinas,
      borderSide: BorderSide(color: tokens.borde),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: _esquinas,
      borderSide: BorderSide(color: tokens.accion, width: MedidasMaat.marca),
    ),
  );
}

/// Una lista de un diálogo, de la que se elige una opción. Mientras no hay
/// nada elegido, muestra la [pista]. Un [valor] que no está entre las
/// opciones (uno copiado que ya no se ofrece) se muestra igual.
class ListaDelDialogo<T extends Object> extends StatelessWidget {
  const ListaDelDialogo({
    required this.valor,
    required this.opciones,
    required this.alElegir,
    this.pista,
    super.key,
  });

  final T? valor;

  /// Cada valor con el texto que se ve, en el orden de la lista.
  final Map<T, String> opciones;
  final ValueChanged<T> alElegir;
  final String? pista;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final pista = this.pista;
    return Container(
      height: MedidasMaat.campoDialogo,
      padding: _relleno,
      decoration: BoxDecoration(
        border: Border.all(color: tokens.borde),
        borderRadius: _esquinas,
      ),
      child: DropdownButton<T>(
        value: valor,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        hint: pista == null ? null : Text(pista),
        style: TipografiaMaat.celda.copyWith(color: tokens.texto),
        items: [
          for (final MapEntry(:key, :value) in _conElValor().entries)
            DropdownMenuItem(
              value: key,
              child: Text(value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (elegido) => alElegir(elegido!),
      ),
    );
  }

  Map<T, String> _conElValor() => switch (valor) {
    final T valor when !opciones.containsKey(valor) => {
      valor: '$valor',
      ...opciones,
    },
    _ => opciones,
  };
}

/// Un control segmentado de un diálogo: cada opción con su texto, en el
/// orden del mapa, y la elegida en el color de la acción.
class SegmentadoDelDialogo<T extends Object> extends StatelessWidget {
  const SegmentadoDelDialogo({
    required this.valor,
    required this.opciones,
    required this.alElegir,
    super.key,
  });

  final T valor;
  final Map<T, String> opciones;
  final ValueChanged<T> alElegir;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SegmentedButton<T>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      segments: [
        for (final MapEntry(:key, :value) in opciones.entries)
          ButtonSegment(value: key, label: Text(value)),
      ],
      selected: {valor},
      onSelectionChanged: (elegidos) => alElegir(elegidos.single),
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: tokens.accion,
        selectedForegroundColor: tokens.onAccion,
      ),
    );
  }
}

/// «Cancelar», que cierra el diálogo sin respuesta, y el [verbo]. Sin
/// [alConfirmar], el verbo se ve atenuado a 0.45 y no se esconde: le falta
/// algo al formulario o ya va en camino.
class BotonesDelDialogo extends StatelessWidget {
  const BotonesDelDialogo({
    required this.verbo,
    required this.alConfirmar,
    super.key,
  });

  final String verbo;
  final VoidCallback? alConfirmar;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: _separacion,
      children: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        AccionAtenuable(
          texto: verbo,
          alto: MedidasMaat.botonDialogo,
          alTocar: alConfirmar,
        ),
      ],
    );
  }
}
