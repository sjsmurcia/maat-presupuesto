import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/nombres_del_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/piezas_del_dialogo.dart';

const _separacion = 12.0;
const _separacionCorta = 4.0;
const _anchoDelMes = 150.0;
const _anchoDelMonto = 170.0;

/// Lo que hace cada tipo, debajo del control que lo elige.
const Map<String, String> _pistasDelTipo = {
  'TRASLADO':
      'Un traslado mueve un monto de una línea o un mes a otro y no cambia '
      'el total del año.',
  'AUMENTO': 'Un aumento sube una línea en un mes y sube el total del año.',
  'REBAJA': 'Una rebaja baja una línea en un mes y baja el total del año.',
};

final Map<int, String> _meses = {
  for (var mes = 1; mes <= 12; mes++) mes: nombreConMayuscula(mes),
};

/// Una línea y su mes, de un lado del ajuste; null mientras no se eligen.
typedef LineaYMes = ({String? linea, int? mes});

/// Traslado, Aumento o Rebaja, con lo que hace el elegido debajo.
class TiposDeAjuste extends StatelessWidget {
  const TiposDeAjuste(this.tipo, {required this.alElegir, super.key});

  final String tipo;
  final ValueChanged<String> alElegir;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _separacionCorta,
      children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          segments: [
            for (final MapEntry(:key, :value) in nombresDelTipo.entries)
              ButtonSegment(value: key, label: Text(value)),
          ],
          selected: {tipo},
          onSelectionChanged: (elegidos) => alElegir(elegidos.single),
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: tokens.accion,
            selectedForegroundColor: tokens.onAccion,
          ),
        ),
        Text(
          _pistasDelTipo[tipo]!,
          style: TipografiaMaat.nota.copyWith(color: tokens.tenue),
        ),
      ],
    );
  }
}

/// La línea y el mes de un lado: de dónde sale o a dónde llega el monto.
class CamposDelLado extends StatelessWidget {
  const CamposDelLado({
    required this.rotulo,
    required this.lado,
    required this.lineas,
    required this.alCambiar,
    super.key,
  });

  final String rotulo;
  final LineaYMes lado;

  /// Cada id con el texto que se ve.
  final Map<String, String> lineas;
  final ValueChanged<LineaYMes> alCambiar;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: _separacion,
      children: [
        Expanded(
          child: CampoDelDialogo(
            rotulo: rotulo,
            child: ListaDelDialogo<String>(
              valor: lado.linea,
              opciones: lineas,
              pista: 'Elige una línea',
              alElegir: (linea) => alCambiar((linea: linea, mes: lado.mes)),
            ),
          ),
        ),
        SizedBox(
          width: _anchoDelMes,
          child: CampoDelDialogo(
            rotulo: 'Mes',
            child: ListaDelDialogo<int>(
              valor: lado.mes,
              opciones: _meses,
              alElegir: (mes) => alCambiar((linea: lado.linea, mes: mes)),
            ),
          ),
        ),
      ],
    );
  }
}

/// El monto en lempiras y el motivo. El monto solo deja escribir cifras,
/// comas y puntos: si se lee como número lo decide el formulario.
class MontoYMotivo extends StatelessWidget {
  const MontoYMotivo({
    required this.monto,
    required this.motivo,
    required this.alCambiar,
    super.key,
  });

  final TextEditingController monto;
  final TextEditingController motivo;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: _separacion,
      children: [
        SizedBox(
          width: _anchoDelMonto,
          child: CampoDelDialogo(
            rotulo: 'Monto (L)',
            child: _Monto(monto, alCambiar: alCambiar),
          ),
        ),
        Expanded(
          child: CampoDelDialogo(
            rotulo: 'Motivo',
            child: TextField(
              controller: motivo,
              style: TipografiaMaat.celda,
              decoration: decoracionDelDialogo(context),
              onChanged: (_) => alCambiar(),
            ),
          ),
        ),
      ],
    );
  }
}

class _Monto extends StatelessWidget {
  const _Monto(this.monto, {required this.alCambiar});

  final TextEditingController monto;
  final VoidCallback alCambiar;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: monto,
      textAlign: TextAlign.end,
      style: TipografiaMaat.monto,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
      decoration: decoracionDelDialogo(context),
      onChanged: (_) => alCambiar(),
    );
  }
}
