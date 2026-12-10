import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/celda_monto.dart';
import 'package:maat_presupuesto/core/widgets/chip_de_lectura.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/resumen_del_acumulado.dart';

const _separacion = 8.0;
const _anchoDelCodigo = 64.0;
const _anchoDelMonto = 130.0;
const _anchoDeLaLectura = 120.0;
const _relleno = EdgeInsets.symmetric(horizontal: 8);

/// Las cuentas que más se apartaron en el mes, de la mayor a la menor. El
/// color lo da la lectura, no el signo: un ahorro en gastos no es una alarma
/// (D136).
class MayoresVariaciones extends StatelessWidget {
  const MayoresVariaciones(this.variaciones, {required this.mes, super.key});

  final List<VariacionDelMes> variaciones;
  final int mes;

  @override
  Widget build(BuildContext context) {
    final nombre = nombreDelMes(mes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        TituloDeSeccion('Mayores variaciones de $nombre'),
        if (variaciones.isEmpty)
          Text(
            'Ninguna cuenta se apartó de lo presupuestado en $nombre.',
            style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
          ),
        for (final variacion in variaciones) _Fila(variacion),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.variacion);

  final VariacionDelMes variacion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      height: MedidasMaat.filaLectura,
      padding: _relleno,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.bordeVar)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _anchoDelCodigo,
            child: Text(variacion.cuenta, style: TipografiaMaat.codigo),
          ),
          Expanded(
            child: Text(variacion.nombre, overflow: TextOverflow.ellipsis),
          ),
          SizedBox(
            width: _anchoDelMonto,
            child: CeldaMonto(variacion.celda.variacion),
          ),
          SizedBox(
            width: _anchoDeLaLectura,
            child: Align(
              alignment: Alignment.centerRight,
              child: ChipDeLectura(variacion.celda),
            ),
          ),
        ],
      ),
    );
  }
}
