import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/celda_monto.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_del_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/nombres_del_presupuesto.dart';

const _anchoLinea = 320.0;
const _anchoResponsable = 160.0;
const _anchoMes = 94.0;
const _anchoAnio = 116.0;
const _meses = 12;
const _separacionChip = 6.0;
const _relleno = EdgeInsets.symmetric(horizontal: 8);
const _sangria = EdgeInsets.only(left: 24, right: 8);

/// Las líneas de detalle con sus 12 meses y su año. La fila de cada línea
/// es su original; si tiene ajustes aprobados, debajo va cada uno con su
/// motivo y después el vigente, como el reporte de presupuesto de SAP (D118).
class LineasDelPresupuesto extends StatelessWidget {
  const LineasDelPresupuesto({
    required this.lineas,
    required this.areas,
    this.accionesDe,
    super.key,
  });

  final List<LineaDeLaVista> lineas;

  /// Las acciones de cada línea, junto a su nombre; null en un ejercicio que
  /// ya no se edita.
  final Widget Function(LineaDeDetalle linea)? accionesDe;

  /// El nombre de cada área por su id.
  final Map<String, String> areas;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: MedidasMaat.margenLateral,
      ),
      child: Column(
        children: [
          const _Encabezado(),
          for (final linea in lineas)
            _Linea(
              linea,
              responsable: areas[linea.linea.areaId] ?? '',
              acciones: accionesDe?.call(linea.linea),
            ),
        ],
      ),
    );
  }
}

/// Las columnas de la tabla, iguales en el encabezado y en cada fila.
class _Fila extends StatelessWidget {
  const _Fila({
    required this.concepto,
    required this.meses,
    required this.anio,
    this.responsable = const SizedBox.shrink(),
    this.alto = MedidasMaat.filaLectura,
  });

  final Widget concepto;
  final Widget responsable;
  final List<Widget> meses;
  final Widget anio;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: alto,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tokens.bordeVar)),
      ),
      child: Row(
        children: [
          SizedBox(width: _anchoLinea, child: concepto),
          _Celda(ancho: _anchoResponsable, child: responsable),
          for (final mes in meses) _Celda(ancho: _anchoMes, child: mes),
          _Celda(ancho: _anchoAnio, child: anio),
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
  Widget build(BuildContext context) => SizedBox(
    width: ancho,
    child: Padding(padding: _relleno, child: child),
  );
}

class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    final estilo = TipografiaMaat.encabezado.copyWith(
      color: context.tokens.tenue,
    );
    return _Fila(
      alto: MedidasMaat.encabezadoTabla,
      concepto: Padding(
        padding: _relleno,
        child: Text('CUENTA · LÍNEA DE DETALLE', style: estilo),
      ),
      responsable: Text('RESPONSABLE', style: estilo),
      meses: [
        for (var mes = 1; mes <= _meses; mes++)
          Text(
            mesCorto(mes).toUpperCase(),
            style: estilo,
            textAlign: TextAlign.right,
          ),
      ],
      anio: Text('AÑO', style: estilo, textAlign: TextAlign.right),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea(this.linea, {required this.responsable, this.acciones});

  final LineaDeLaVista linea;
  final String responsable;
  final Widget? acciones;

  @override
  Widget build(BuildContext context) {
    final original = linea.fila.montos;
    return Column(
      children: [
        _Fila(
          concepto: _NombreDeLaLinea(linea.linea, acciones: acciones),
          responsable: Text(
            responsable,
            style: TipografiaMaat.celda,
            overflow: TextOverflow.ellipsis,
          ),
          meses: [for (final monto in original.meses) CeldaMonto(monto)],
          anio: CeldaMonto(original.total),
        ),
        for (final movimientos in _porAjuste(linea.ajustes))
          _FilaDelAjuste(movimientos),
        if (linea.ajustes.isNotEmpty) _FilaDelVigente(linea.vigente),
      ],
    );
  }
}

/// Los movimientos de la línea juntos por su ajuste, en el orden en que
/// llegan: un traslado entre dos meses de la misma línea va en una fila.
List<List<AjusteDeLaLinea>> _porAjuste(List<AjusteDeLaLinea> ajustes) {
  final porAjuste = <String, List<AjusteDeLaLinea>>{};
  for (final ajuste in ajustes) {
    (porAjuste[ajuste.ajusteId] ??= []).add(ajuste);
  }
  return porAjuste.values.toList();
}

class _NombreDeLaLinea extends StatelessWidget {
  const _NombreDeLaLinea(this.linea, {this.acciones});

  final LineaDeDetalle linea;
  final Widget? acciones;

  @override
  Widget build(BuildContext context) {
    final generico = linea.generico;
    return Padding(
      padding: _relleno,
      child: Row(
        spacing: _separacionChip,
        children: [
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: linea.cuenta, style: TipografiaMaat.codigo),
                  TextSpan(text: ' · ${linea.descripcion}'),
                ],
              ),
              style: TipografiaMaat.celda,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (generico != null)
            MaatChip.conTexto(generico, TonoDeChip.contornoAccion),
          ?acciones,
        ],
      ),
    );
  }
}

/// Un ajuste aprobado de la línea: su tipo, su motivo y lo que movió en
/// cada mes. El año es la suma de sus movimientos en esta línea.
class _FilaDelAjuste extends StatelessWidget {
  const _FilaDelAjuste(this.movimientos);

  final List<AjusteDeLaLinea> movimientos;

  @override
  Widget build(BuildContext context) {
    final primero = movimientos.first;
    final tipo = nombresDelTipo[primero.tipo] ?? primero.tipo;
    final porMes = _sumarPorMes(movimientos);
    final concepto = '$tipo · ${primero.motivo}';
    return _Fila(
      // El motivo puede ser largo: entero, al pasar el puntero.
      concepto: Tooltip(
        message: concepto,
        child: Padding(
          padding: _sangria,
          child: Text(
            concepto,
            style: TipografiaMaat.celda.copyWith(color: context.tokens.tenue),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      meses: [
        for (var mes = 1; mes <= _meses; mes++)
          switch (porMes[mes]) {
            final Decimal monto => CeldaMonto(monto),
            null => const SizedBox.shrink(),
          },
      ],
      anio: CeldaMonto(porMes.values.reduce((a, b) => a + b)),
    );
  }
}

Map<int, Decimal> _sumarPorMes(List<AjusteDeLaLinea> movimientos) {
  final porMes = <int, Decimal>{};
  for (final movimiento in movimientos) {
    porMes[movimiento.mes] =
        (porMes[movimiento.mes] ?? Decimal.zero) + movimiento.monto;
  }
  return porMes;
}

class _FilaDelVigente extends StatelessWidget {
  const _FilaDelVigente(this.vigente);

  final Montos vigente;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: FontWeight.w600),
      child: _Fila(
        concepto: const Padding(padding: _sangria, child: Text('Vigente')),
        meses: [for (final monto in vigente.meses) CeldaMonto(monto)],
        anio: CeldaMonto(vigente.total),
      ),
    );
  }
}
