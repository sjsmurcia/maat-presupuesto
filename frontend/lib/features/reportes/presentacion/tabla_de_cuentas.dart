import 'dart:math';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/celda_monto.dart';
import 'package:maat_presupuesto/core/widgets/chip_de_lectura.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/resumen_del_acumulado.dart';

const _separacion = 8.0;
const _anchoMinimoDeCuenta = 240.0;
const _anchoDelMonto = 104.0;
const _anchoDeLaLectura = 150.0;
const _relleno = EdgeInsets.symmetric(horizontal: 8);
const _columnasDeMonto = ['Presup.', 'Real', 'Variación'];
final double _anchoDelGrupo =
    _anchoDelMonto * _columnasDeMonto.length + _anchoDeLaLectura;

final double _anchoMinimo =
    _anchoMinimoDeCuenta + _anchoDelGrupo * RangoDelReporte.values.length;

/// Cada cuenta de la naturaleza con su mes y su acumulado. Si no cabe, se
/// desplaza a lo ancho.
class TablaDeCuentas extends StatelessWidget {
  const TablaDeCuentas(this.cuentas, {required this.mes, super.key});

  final List<CuentaDelReporte> cuentas;
  final int mes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        const TituloDeSeccion('Por cuenta'),
        LayoutBuilder(
          builder: (context, limites) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: max(limites.maxWidth, _anchoMinimo),
              child: Column(
                children: [
                  _Encabezado(mes),
                  for (final cuenta in cuentas) _FilaDeCuenta(cuenta),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// «MES · MARZO» y «ACUMULADO · ENERO A MARZO».
String _tituloDelGrupo(RangoDelReporte rango, int mes) => switch (rango) {
  RangoDelReporte.mes => 'Mes · ${nombreDelMes(mes)}',
  RangoDelReporte.acumulado =>
    mes == 1 ? 'Acumulado · enero' : 'Acumulado · enero a ${nombreDelMes(mes)}',
};

class _Encabezado extends StatelessWidget {
  const _Encabezado(this.mes);

  final int mes;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final grupo = TextStyle(color: tokens.tenue, fontWeight: FontWeight.w600);
    return DefaultTextStyle.merge(
      style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
      child: Column(
        children: [
          _Renglon(
            enLaCuenta: const SizedBox.shrink(),
            porRango: (rango) => [
              _Celda(
                ancho: _anchoDelGrupo,
                child: Text(
                  _tituloDelGrupo(rango, mes).toUpperCase(),
                  style: grupo,
                ),
              ),
            ],
          ),
          _Renglon(
            enLaCuenta: const Text('CUENTA'),
            porRango: (_) => [
              for (final columna in _columnasDeMonto)
                _Celda(
                  ancho: _anchoDelMonto,
                  child: Text(columna.toUpperCase(), textAlign: TextAlign.end),
                ),
              const _Celda(ancho: _anchoDeLaLectura, child: Text('LECTURA')),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilaDeCuenta extends StatelessWidget {
  const _FilaDeCuenta(this.cuenta);

  final CuentaDelReporte cuenta;

  @override
  Widget build(BuildContext context) {
    return _Renglon(
      alto: MedidasMaat.filaLectura,
      enLaCuenta: Text(
        '${cuenta.cuenta} ${cuenta.nombre}',
        overflow: TextOverflow.ellipsis,
        style: TipografiaMaat.celda,
      ),
      porRango: (rango) => _celdas(rango, cuenta.celdas[rango]!),
    );
  }
}

/// Lo de una cuenta en un rango: los tres montos y la lectura.
List<Widget> _celdas(RangoDelReporte rango, Celda celda) => [
  for (final monto in [celda.presupuesto, celda.real, celda.variacion])
    _Celda(ancho: _anchoDelMonto, child: CeldaMonto(monto)),
  _Celda(
    ancho: _anchoDeLaLectura,
    child: Align(
      alignment: Alignment.centerLeft,
      child: ChipDeLectura(
        celda,
        conPalabra: rango == RangoDelReporte.acumulado,
      ),
    ),
  ),
];

/// Una línea de la tabla: la cuenta a la izquierda, que toma lo que sobra,
/// y un grupo de columnas por rango, separado con una línea.
class _Renglon extends StatelessWidget {
  const _Renglon({
    required this.enLaCuenta,
    required this.porRango,
    this.alto = MedidasMaat.encabezadoBanda,
  });

  final Widget enLaCuenta;
  final List<Widget> Function(RangoDelReporte rango) porRango;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final separador = BorderSide(color: context.tokens.bordeVar);
    return Container(
      height: alto,
      decoration: BoxDecoration(border: Border(bottom: separador)),
      child: Row(
        children: [
          Expanded(
            child: Padding(padding: _relleno, child: enLaCuenta),
          ),
          for (final rango in RangoDelReporte.values)
            Container(
              decoration: BoxDecoration(border: Border(left: separador)),
              child: Row(children: porRango(rango)),
            ),
        ],
      ),
    );
  }
}

class _Celda extends StatelessWidget {
  const _Celda({required this.ancho, required this.child});

  final double ancho;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: ancho,
      child: Padding(padding: _relleno, child: child),
    );
  }
}
