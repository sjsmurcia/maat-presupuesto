import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// El cero se apaga para que la vista vaya a los montos que sí hay.
const _opacidadCero = 0.6;

/// Un monto de solo lectura, a la derecha de su celda y en cifras
/// tabulares para que la columna alinee.
class CeldaMonto extends StatelessWidget {
  const CeldaMonto(this.monto, {super.key});

  final Decimal monto;

  @override
  Widget build(BuildContext context) {
    final esCero = monto == Decimal.zero;
    final tenue = context.tokens.tenue.withValues(alpha: _opacidadCero);
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        formatearMonto(monto),
        textAlign: TextAlign.right,
        style: TipografiaMaat.monto.copyWith(color: esCero ? tenue : null),
      ),
    );
  }
}
