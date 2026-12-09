import 'dart:math';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/avisos/motivos.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/celda_monto.dart';
import 'package:maat_presupuesto/core/widgets/chip_de_lectura.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/meses.dart';

const _anchoMinimoDeCuenta = 240.0;
const _relleno = EdgeInsets.symmetric(horizontal: 8);

typedef _Anchos = ({double monto, double lectura});

// Los del lienzo, con lo que pide una cifra de millones en 13px.
const _anchos = <Rango, _Anchos>{
  Rango.mes: (monto: 100, lectura: 84),
  Rango.periodo: (monto: 100, lectura: 84),
  Rango.acumulado: (monto: 104, lectura: 150),
};

const Map<Rango, String> _titulos = {
  Rango.mes: 'Mes',
  Rango.periodo: 'Período',
  Rango.acumulado: 'Acumulado',
};

const _columnasDeMonto = ['Presup.', 'Ejecutado', 'Variación'];

const Map<String, String> _rotulosDeTotal = {
  'INGRESO': 'Total de ingresos',
  'COSTO': 'Total de costos',
  'GASTO': 'Total de gastos',
};

double _anchoDelGrupo(Rango rango) =>
    _anchos[rango]!.monto * _columnasDeMonto.length + _anchos[rango]!.lectura;

final double _anchoMinimo = Rango.values.fold(
  _anchoMinimoDeCuenta,
  (suma, rango) => suma + _anchoDelGrupo(rango),
);

/// Las cuentas de un área con su mes, su período y su acumulado. Al pie van
/// un total por naturaleza (D107), el total con sus sub-áreas si las tiene
/// (D109) y lo que se quedó en sus genéricos (D110). Si no cabe, se desplaza
/// a lo ancho.
class TablaDelTablero extends StatelessWidget {
  const TablaDelTablero({
    required this.meses,
    required this.cuentas,
    required this.totales,
    required this.avisos,
    this.totalesConSubAreas,
    super.key,
  });

  final Map<Rango, MesesDelRango> meses;
  final List<FilaDelTablero> cuentas;
  final List<FilaDelTablero> totales;
  final List<AvisoDelTablero> avisos;

  /// Null en un área sin sub-áreas.
  final List<FilaDelTablero>? totalesConSubAreas;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, limites) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: max(limites.maxWidth, _anchoMinimo),
          child: Column(
            children: [
              _Encabezado(meses),
              for (final cuenta in cuentas) _FilaDeCuenta(cuenta),
              for (final total in totales) _FilaDeTotal(total),
              for (final total
                  in totalesConSubAreas ?? const <FilaDelTablero>[])
                _FilaDeTotal(total, conSubAreas: true),
              if (avisos.isNotEmpty) const _BandaDeAvisos(),
              for (final aviso in avisos) _FilaDeAviso(aviso),
            ],
          ),
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado(this.meses);

  final Map<Rango, MesesDelRango> meses;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DefaultTextStyle.merge(
      style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
      child: Column(children: [_grupos(tokens), _columnas()]),
    );
  }

  /// Arriba, cada rango con sus meses: «MES · OCTUBRE».
  Widget _grupos(TokensMaat tokens) {
    final grupo = TextStyle(color: tokens.tenue, fontWeight: FontWeight.w600);
    return _Renglon(
      alto: MedidasMaat.encabezadoBanda,
      borde: BorderSide(color: tokens.borde),
      enLaCuenta: const SizedBox.shrink(),
      porRango: (rango) => [
        _Celda(
          ancho: _anchoDelGrupo(rango),
          child: Text(
            '${_titulos[rango]} · ${rotuloDeMeses(meses[rango]!)}'
                .toUpperCase(),
            style: grupo,
          ),
        ),
      ],
    );
  }

  /// Abajo, las columnas de cada rango.
  Widget _columnas() => _Renglon(
    alto: MedidasMaat.encabezadoBanda,
    enLaCuenta: const Text('CUENTA'),
    porRango: (rango) => [
      for (final columna in _columnasDeMonto)
        _Celda(
          ancho: _anchos[rango]!.monto,
          child: Text(columna.toUpperCase(), textAlign: TextAlign.end),
        ),
      _Celda(
        ancho: _anchos[rango]!.lectura,
        child: const Text('LECTURA'),
      ),
    ],
  );
}

class _FilaDeCuenta extends StatelessWidget {
  const _FilaDeCuenta(this.cuenta);

  final FilaDelTablero cuenta;

  @override
  Widget build(BuildContext context) {
    return _Renglon(
      alto: MedidasMaat.filaLectura,
      enLaCuenta: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: cuenta.cuenta, style: TipografiaMaat.codigo),
            TextSpan(text: ' ${cuenta.nombre}'),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      porRango: (rango) => _celdas(rango, cuenta.celdas[rango]!),
    );
  }
}

class _FilaDeTotal extends StatelessWidget {
  const _FilaDeTotal(this.total, {this.conSubAreas = false});

  final FilaDelTablero total;

  /// Si suma lo propio con todo lo de abajo (D109).
  final bool conSubAreas;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: FontWeight.w600),
      child: _Renglon(
        alto: MedidasMaat.pieTotales,
        fondo: tokens.chrome,
        borde: BorderSide(color: tokens.borde),
        enLaCuenta: Text(
          '${_rotulosDeTotal[total.naturaleza]}'
          '${conSubAreas ? ' con sub-áreas' : ''}',
        ),
        porRango: (rango) => _celdas(rango, total.celdas[rango]!),
      ),
    );
  }
}

class _BandaDeAvisos extends StatelessWidget {
  const _BandaDeAvisos();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return _Renglon(
      alto: MedidasMaat.encabezadoBanda,
      borde: BorderSide(color: tokens.borde),
      enLaCuenta: Text(
        'LO QUE QUEDÓ EN SUS GENÉRICOS',
        style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
      ),
      porRango: (rango) => [
        _Celda(ancho: _anchoDelGrupo(rango), child: const SizedBox.shrink()),
      ],
    );
  }
}

class _FilaDeAviso extends StatelessWidget {
  const _FilaDeAviso(this.aviso);

  final AvisoDelTablero aviso;

  @override
  Widget build(BuildContext context) {
    final motivo = motivoEnPalabras(aviso.motivo);
    return _Renglon(
      alto: MedidasMaat.filaLectura,
      // El motivo puede no caber: entero, al pasar el puntero.
      enLaCuenta: Tooltip(
        message: motivo,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: aviso.generico, style: TipografiaMaat.codigo),
              TextSpan(text: ' · cuenta ${aviso.cuenta} · $motivo'),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      porRango: (rango) => _montosDelAviso(rango, aviso.montos[rango]!),
    );
  }
}

/// Lo presupuestado y lo real de un aviso en un rango. La variación y la
/// lectura quedan vacías: la API no las manda para un aviso.
List<Widget> _montosDelAviso(Rango rango, MontosDelAviso montos) {
  final anchos = _anchos[rango]!;
  return [
    for (final monto in [montos.presupuesto, montos.real])
      _Celda(ancho: anchos.monto, child: CeldaMonto(monto)),
    _Celda(
      ancho: anchos.monto + anchos.lectura,
      child: const SizedBox.shrink(),
    ),
  ];
}

/// Lo de una fila en un rango: los tres montos y la lectura.
List<Widget> _celdas(Rango rango, Celda celda) {
  final anchos = _anchos[rango]!;
  return [
    for (final monto in [celda.presupuesto, celda.real, celda.variacion])
      _Celda(ancho: anchos.monto, child: CeldaMonto(monto)),
    _Celda(
      ancho: anchos.lectura,
      child: Align(
        alignment: Alignment.centerLeft,
        child: ChipDeLectura(celda, conPalabra: rango == Rango.acumulado),
      ),
    ),
  ];
}

/// Una línea de la tabla: la cuenta a la izquierda, que toma lo que sobra,
/// y un grupo de columnas por rango, separado con una línea.
class _Renglon extends StatelessWidget {
  const _Renglon({
    required this.alto,
    required this.enLaCuenta,
    required this.porRango,
    this.fondo,
    this.borde,
  });

  final double alto;
  final Widget enLaCuenta;
  final List<Widget> Function(Rango rango) porRango;
  final Color? fondo;

  /// La línea de arriba; sin ella, la fila lleva la suave de abajo.
  final BorderSide? borde;

  @override
  Widget build(BuildContext context) {
    final separador = BorderSide(color: context.tokens.bordeVar);
    final linea = borde;
    return Container(
      height: alto,
      decoration: BoxDecoration(
        color: fondo,
        border: linea == null ? Border(bottom: separador) : Border(top: linea),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(padding: _relleno, child: enLaCuenta),
          ),
          for (final rango in Rango.values)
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
