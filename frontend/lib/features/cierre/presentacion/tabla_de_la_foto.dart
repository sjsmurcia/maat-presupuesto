import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/celda_monto.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/cierre/datos/foto_del_cierre.dart';

const _anchoMinimo = 900.0;
const _relleno = EdgeInsets.symmetric(horizontal: 8);
const _separacion = 6.0;

typedef _Columna = ({String titulo, double? ancho, Alignment alineacion});

/// Las columnas de la tabla; la de ancho null se queda con lo que sobra.
const List<_Columna> _columnas = [
  (titulo: 'CUENTA', ancho: 80, alineacion: Alignment.centerLeft),
  (titulo: 'DÓNDE CAYÓ', ancho: null, alineacion: Alignment.centerLeft),
  (titulo: 'VIENE DE', ancho: 110, alineacion: Alignment.centerLeft),
  (titulo: 'PRESUPUESTO', ancho: 120, alineacion: Alignment.centerRight),
  (titulo: 'REAL DEL MES', ancho: 130, alineacion: Alignment.centerRight),
  (titulo: 'DESTINO', ancho: 150, alineacion: Alignment.centerLeft),
];

/// El tono del chip de cada destino. Lo que se quedó en el genérico con un
/// motivo va en borrador, como los avisos que no bloquean.
const Map<String, TonoDeChip> _tonos = {
  'DIRECTO': TonoDeChip.cuadra,
  'DISTRIBUIDO': TonoDeChip.info,
  'CENTRALIZADO': TonoDeChip.inmutable,
};

/// Las filas de la foto tal como las manda la API, con su total. Se
/// desliza a lo ancho en una pantalla angosta en vez de apretarse.
class TablaDeLaFoto extends StatelessWidget {
  const TablaDeLaFoto({required this.foto, required this.areas, super.key});

  final FotoDelCierre foto;

  /// El nombre de cada área por su id; sin nombre, se muestra el id.
  final Map<String, String> areas;

  @override
  Widget build(BuildContext context) {
    final estilo = TipografiaMaat.encabezado.copyWith(
      color: context.tokens.tenue,
    );
    return LayoutBuilder(
      builder: (context, limites) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: math.max(limites.maxWidth, _anchoMinimo),
          child: Column(
            children: [
              _Fila(
                alto: MedidasMaat.encabezadoTabla,
                celdas: [
                  for (final c in _columnas) Text(c.titulo, style: estilo),
                ],
              ),
              for (final fila in foto.filas)
                _FilaDelReparto(fila, area: areas[fila.areaId]),
              _Total(foto),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaDelReparto extends StatelessWidget {
  const _FilaDelReparto(this.fila, {required this.area});

  final FilaDeLaFoto fila;
  final String? area;

  @override
  Widget build(BuildContext context) {
    final tono = fila.motivo == null
        ? _tonos[fila.destino] ?? TonoDeChip.contorno
        : TonoDeChip.borrador;
    // Solo se nombra el origen cuando el monto llegó de otro centro.
    final vieneDe = fila.origen == fila.centro ? '' : fila.origen ?? '';
    return _Fila(
      alto: MedidasMaat.filaLectura,
      celdas: [
        Text(fila.cuenta, style: TipografiaMaat.codigo),
        _DondeCayo(centro: fila.centro, area: area ?? fila.areaId),
        Text(vieneDe, style: TipografiaMaat.codigo),
        CeldaMonto(fila.presupuesto),
        CeldaMonto(fila.real),
        MaatChip.conTexto(fila.destino, tono),
      ],
    );
  }
}

class _DondeCayo extends StatelessWidget {
  const _DondeCayo({required this.centro, required this.area});

  final String? centro;
  final String area;

  @override
  Widget build(BuildContext context) {
    final estiloArea = TipografiaMaat.celda.copyWith(
      color: context.tokens.tenue,
    );
    return Row(
      spacing: _separacion,
      children: [
        if (centro case final centro?)
          Text(centro, style: TipografiaMaat.codigo),
        Flexible(
          child: Text(area, style: estiloArea, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.foto);

  final FotoDelCierre foto;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: FontWeight.w600),
      child: _Fila(
        alto: MedidasMaat.pieTotales,
        fondo: context.tokens.chrome,
        celdas: [
          const SizedBox.shrink(),
          const Text('Total del mes'),
          const SizedBox.shrink(),
          CeldaMonto(foto.totalPresupuesto),
          CeldaMonto(foto.totalReal),
          const SizedBox.shrink(),
        ],
      ),
    );
  }
}

/// Una fila con una celda por columna, cada una con su ancho.
class _Fila extends StatelessWidget {
  const _Fila({required this.alto, required this.celdas, this.fondo});

  final double alto;
  final List<Widget> celdas;
  final Color? fondo;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: alto,
      decoration: BoxDecoration(
        color: fondo,
        border: Border(bottom: BorderSide(color: context.tokens.bordeVar)),
      ),
      child: Row(
        children: [
          for (final (indice, celda) in celdas.indexed)
            _Celda(_columnas[indice], child: celda),
        ],
      ),
    );
  }
}

class _Celda extends StatelessWidget {
  const _Celda(this.columna, {required this.child});

  final _Columna columna;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final caja = Container(
      padding: _relleno,
      alignment: columna.alineacion,
      child: child,
    );
    return switch (columna.ancho) {
      final ancho? => SizedBox(width: ancho, child: caja),
      null => Expanded(child: caja),
    };
  }
}
