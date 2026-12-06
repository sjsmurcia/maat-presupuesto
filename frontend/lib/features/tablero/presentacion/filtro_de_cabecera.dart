import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

const _separacion = 12.0;
const _relleno = EdgeInsets.symmetric(horizontal: 10);

/// Un filtro de la cabecera: su rótulo y una lista de la que se elige una
/// opción, con el alto de los campos de filtro.
class FiltroDeCabecera<T extends Object> extends StatelessWidget {
  const FiltroDeCabecera({
    required this.rotulo,
    required this.ancho,
    required this.valor,
    required this.opciones,
    required this.alElegir,
    super.key,
  });

  final String rotulo;
  final double ancho;

  /// Null mientras no hay opciones.
  final T? valor;

  /// Cada valor con el texto que se ve, en el orden de la lista.
  final Map<T, String> opciones;
  final ValueChanged<T> alElegir;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _separacion,
      children: [
        Text(
          rotulo.toUpperCase(),
          style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
        ),
        Container(
          width: ancho,
          height: MedidasMaat.campoFiltro,
          padding: _relleno,
          decoration: BoxDecoration(
            border: Border.all(color: tokens.borde),
            borderRadius: BorderRadius.circular(MedidasMaat.radio),
          ),
          child: DropdownButton<T>(
            value: valor,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            style: TipografiaMaat.celda.copyWith(color: tokens.texto),
            items: [
              for (final MapEntry(:key, :value) in opciones.entries)
                DropdownMenuItem(value: key, child: Text(value)),
            ],
            onChanged: (elegido) => alElegir(elegido!),
          ),
        ),
      ],
    );
  }
}
