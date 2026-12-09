import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/resumen_del_acumulado.dart';

const _separacion = 8.0;
const _alto = 200.0;
const _altoDeLosMeses = 20.0;
const _anchoDelEje = 96.0;
const _espacioDelEje = 8.0;

/// Lo que pide la cifra de la guía de arriba para no quedar cortada.
const _margenArriba = 8.0;
const _proporcionDeLaBarra = 0.55;
const _grosorDeLaLinea = 2.0;
const _radioDelPunto = 3.5;
const _lineasGuia = 4;
const _muestraDeLeyenda = 12.0;

/// Lo presupuestado y lo real de cada mes, de enero al elegido: lo real en
/// barras y el presupuesto vigente en línea, para que se distingan por la
/// forma y no solo por el color (D136).
class GraficaDeLaSerie extends StatelessWidget {
  const GraficaDeLaSerie(this.serie, {super.key});

  final List<MesDeLaSerie> serie;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        const TituloDeSeccion('Mes a mes'),
        _Leyenda(tokens),
        Semantics(
          label:
              'Presupuesto vigente contra real, de enero a '
              '${nombreDelMes(serie.last.mes)}',
          child: SizedBox(
            height: _alto + _altoDeLosMeses,
            width: double.infinity,
            child: CustomPaint(painter: _Pintor(serie, tokens)),
          ),
        ),
      ],
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda(this.tokens);

  final TokensMaat tokens;

  @override
  Widget build(BuildContext context) {
    final estilo = TipografiaMaat.nota.copyWith(color: tokens.tenue);
    return Row(
      spacing: _separacion,
      children: [
        _muestra(tokens.accion, alto: _muestraDeLeyenda),
        Text('Real', style: estilo),
        const SizedBox(width: _separacion),
        _muestra(tokens.texto, alto: _grosorDeLaLinea),
        Text('Presupuesto vigente', style: estilo),
      ],
    );
  }

  Widget _muestra(Color color, {required double alto}) => Container(
    width: _muestraDeLeyenda,
    height: alto,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(MedidasMaat.radio),
    ),
  );
}

class _Pintor extends CustomPainter {
  _Pintor(this.serie, this.tokens);

  final List<MesDeLaSerie> serie;
  final TokensMaat tokens;

  /// El tope de la escala: el mayor monto del año, presupuesto o real.
  late final double _tope = serie.fold(
    0,
    (tope, mes) => max(tope, max(_numero(mes.presupuesto), _numero(mes.real))),
  );

  @override
  void paint(Canvas canvas, Size tamano) {
    final area = Rect.fromLTRB(
      _anchoDelEje + _espacioDelEje,
      _margenArriba,
      tamano.width,
      _alto,
    );
    _pintarGuias(canvas, area);
    _pintarBarras(canvas, area);
    _pintarLinea(canvas, area);
    _pintarMeses(canvas, area);
  }

  double _anchoDeMes(Rect area) => area.width / serie.length;

  double _centro(Rect area, int indice) =>
      area.left + _anchoDeMes(area) * (indice + 0.5);

  double _altura(Rect area, Decimal monto) => _tope == 0
      ? area.bottom
      : area.bottom - area.height * _numero(monto) / _tope;

  void _pintarGuias(Canvas canvas, Rect area) {
    final guia = Paint()..color = tokens.bordeVar;
    for (var linea = 0; linea <= _lineasGuia; linea++) {
      final fraccion = linea / _lineasGuia;
      final y = area.bottom - area.height * fraccion;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), guia);
      final monto = Decimal.parse((_tope * fraccion).toStringAsFixed(2));
      _escribir(
        canvas,
        formatearMonto(monto),
        Offset(0, y),
        ancho: _anchoDelEje,
      );
    }
  }

  void _pintarBarras(Canvas canvas, Rect area) {
    final barra = Paint()..color = tokens.accion;
    final ancho = _anchoDeMes(area) * _proporcionDeLaBarra;
    for (final (indice, mes) in serie.indexed) {
      final centro = _centro(area, indice);
      final rect = Rect.fromLTRB(
        centro - ancho / 2,
        _altura(area, mes.real),
        centro + ancho / 2,
        area.bottom,
      );
      canvas.drawRect(rect, barra);
    }
  }

  void _pintarLinea(Canvas canvas, Rect area) {
    final pincel = Paint()
      ..color = tokens.texto
      ..strokeWidth = _grosorDeLaLinea
      ..style = PaintingStyle.stroke;
    final puntos = [
      for (final (indice, mes) in serie.indexed)
        Offset(_centro(area, indice), _altura(area, mes.presupuesto)),
    ];
    canvas.drawPath(Path()..addPolygon(puntos, false), pincel);
    final relleno = Paint()..color = tokens.texto;
    for (final punto in puntos) {
      canvas.drawCircle(punto, _radioDelPunto, relleno);
    }
  }

  void _pintarMeses(Canvas canvas, Rect area) {
    for (final (indice, mes) in serie.indexed) {
      final centro = _centro(area, indice);
      _escribir(
        canvas,
        mesCorto(mes.mes),
        Offset(
          centro - _anchoDeMes(area) / 2,
          area.bottom + _altoDeLosMeses / 2,
        ),
        ancho: _anchoDeMes(area),
        alineado: TextAlign.center,
      );
    }
  }

  void _escribir(
    Canvas canvas,
    String texto,
    Offset centroIzquierdo, {
    required double ancho,
    TextAlign alineado = TextAlign.right,
  }) {
    final pintor = TextPainter(
      text: TextSpan(
        text: texto,
        style: TipografiaMaat.nota.copyWith(
          color: tokens.tenue,
          fontFeatures: TipografiaMaat.cifras,
        ),
      ),
      textAlign: alineado,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: ancho, maxWidth: ancho);
    pintor.paint(canvas, centroIzquierdo - Offset(0, pintor.height / 2));
  }

  @override
  bool shouldRepaint(_Pintor anterior) =>
      anterior.serie != serie || anterior.tokens != tokens;
}

/// Solo para dibujar: la escala no necesita centavos exactos.
double _numero(Decimal monto) => monto.toDouble();
