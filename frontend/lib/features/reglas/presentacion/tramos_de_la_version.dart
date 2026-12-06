import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/textos.dart';

const _separacion = 14.0;
const _separacionDeFilas = 6.0;
const _relleno = EdgeInsets.symmetric(horizontal: 12, vertical: 10);
const _anchoDeLaLetra = 18.0;
const _anchoDelPorcentaje = 62.0;

/// Los dos tramos de una versión: primero los montos fijos al mes (D78) y
/// después lo que queda, en pedazos por porcentaje (D43).
class TramosDeLaVersion extends StatelessWidget {
  const TramosDeLaVersion({
    required this.version,
    required this.nombresDeBases,
    super.key,
  });

  final VersionDeRegla version;
  final Map<String, String> nombresDeBases;

  @override
  Widget build(BuildContext context) {
    final fijos = version.fijos;
    final pedazos = version.pedazos;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        Expanded(
          child: MarcoDelTramo(tituloDeLosFijos, [
            for (final fijo in fijos) _Fijo(fijo),
            if (fijos.isEmpty) const SinFijos(),
          ]),
        ),
        Expanded(
          flex: 2,
          child: MarcoDelTramo(
            tituloDeLosPedazos,
            filasDePedazos(pedazos, nombresDeBases),
          ),
        ),
      ],
    );
  }
}

const tituloDeLosFijos = 'Tramo 1 · montos fijos al mes';
const tituloDeLosPedazos = 'Tramo 2 · lo que queda, en pedazos';

/// A, B, C…: la letra con que se nombra cada pedazo.
String letraDelPedazo(int indice) =>
    String.fromCharCode('A'.codeUnitAt(0) + indice);

/// Cada pedazo con su letra, su porcentaje y a dónde va.
List<Widget> filasDePedazos(
  List<Pedazo> pedazos,
  Map<String, String> nombresDeBases,
) => [
  for (final (indice, pedazo) in pedazos.indexed)
    _Pedazo(
      letra: letraDelPedazo(indice),
      porcentaje: '${pedazo.porcentaje} %',
      destino: describirPedazo(pedazo, nombresDeBases),
    ),
];

/// A dónde va un pedazo, en palabras: entero a un centro, o por una base,
/// toda o solo algunos destinos (D43 y D80).
String describirPedazo(Pedazo pedazo, Map<String, String> nombresDeBases) {
  final centro = pedazo.centro;
  if (centro != null) return 'va entero a $centro';
  final base = '«${nombresDeBases[pedazo.baseId] ?? pedazo.baseId}»';
  if (pedazo.todaLaBase) return 'se reparte por toda la base $base';
  return 'se reparte por la base $base, solo entre '
      '${unirConY(pedazo.destinos)}';
}

/// Un tramo de la regla: su título en versalitas y sus filas, en un borde.
class MarcoDelTramo extends StatelessWidget {
  const MarcoDelTramo(this.titulo, this.filas, {super.key});

  final String titulo;
  final List<Widget> filas;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: _relleno,
      decoration: BoxDecoration(
        border: Border.all(color: tokens.bordeVar),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacionDeFilas,
        children: [
          Text(
            titulo.toUpperCase(),
            style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
          ),
          ...filas,
        ],
      ),
    );
  }
}

class _Fijo extends StatelessWidget {
  const _Fijo(this.fijo);

  final MontoFijo fijo;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(fijo.centro, style: TipografiaMaat.codigo)),
        Text(formatearMonto(fijo.monto), style: TipografiaMaat.monto),
      ],
    );
  }
}

class SinFijos extends StatelessWidget {
  const SinFijos({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'Sin montos fijos: todo el gasto va a los pedazos.',
      style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
    );
  }
}

class _Pedazo extends StatelessWidget {
  const _Pedazo({
    required this.letra,
    required this.porcentaje,
    required this.destino,
  });

  final String letra;
  final String porcentaje;
  final String destino;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        SizedBox(
          width: _anchoDeLaLetra,
          child: Text(
            letra,
            style: TipografiaMaat.codigo.copyWith(color: context.tokens.tenue),
          ),
        ),
        SizedBox(
          width: _anchoDelPorcentaje,
          child: Text(
            porcentaje,
            textAlign: TextAlign.right,
            style: TipografiaMaat.monto,
          ),
        ),
        Expanded(child: Text(destino, style: TipografiaMaat.celda)),
      ],
    );
  }
}
