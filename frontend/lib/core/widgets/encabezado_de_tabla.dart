import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// El encabezado de una tabla, entre dos líneas, con sus títulos en el
/// estilo de encabezado. Cada pantalla pone sus celdas, con los anchos de
/// sus columnas.
class EncabezadoDeTabla extends StatelessWidget {
  const EncabezadoDeTabla({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final borde = BorderSide(color: tokens.borde);
    return Container(
      height: MedidasMaat.encabezadoTabla,
      margin: const EdgeInsets.symmetric(horizontal: MedidasMaat.margenLateral),
      decoration: BoxDecoration(
        border: Border(top: borde, bottom: borde),
      ),
      child: DefaultTextStyle.merge(
        style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
        child: Row(children: children),
      ),
    );
  }
}
