import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/chip_de_lectura.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejecucion_por_area.dart';

const _separacion = 12.0;
const _anchoDeTarjeta = 210.0;
const _rellenoDeTarjeta = EdgeInsets.all(14);

/// Lo de enero al mes elegido: el presupuesto vigente, lo real, la variación
/// y lo ejecutado con su lectura (D105 y D118).
class ResumenDelAcumulado extends StatelessWidget {
  const ResumenDelAcumulado(this.total, {required this.mes, super.key});

  final Map<RangoDelReporte, Celda> total;
  final int mes;

  @override
  Widget build(BuildContext context) {
    final celda = total[RangoDelReporte.acumulado]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _separacion,
      children: [
        TituloDeSeccion(tituloDelAcumulado(mes)),
        Wrap(
          spacing: _separacion,
          runSpacing: _separacion,
          children: [
            _Tarjeta('Presupuesto vigente', _Cifra(celda.presupuesto)),
            _Tarjeta('Real', _Cifra(celda.real)),
            _Tarjeta('Variación', _Cifra(celda.variacion)),
            _Tarjeta('Ejecutado', ChipDeLectura(celda, conPalabra: true)),
          ],
        ),
      ],
    );
  }
}

/// «Acumulado de enero a marzo»; en enero, solo «Acumulado de enero».
String tituloDelAcumulado(int mes) => mes == 1
    ? 'Acumulado de enero'
    : 'Acumulado de enero a ${nombreDelMes(mes)}';

/// El título de cada parte del reporte, como los encabezados de tabla.
class TituloDeSeccion extends StatelessWidget {
  const TituloDeSeccion(this.titulo, {super.key});

  final String titulo;

  @override
  Widget build(BuildContext context) {
    return Text(
      titulo.toUpperCase(),
      style: TipografiaMaat.encabezado.copyWith(
        color: context.tokens.tenue,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.rotulo, this.valor);

  final String rotulo;
  final Widget valor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      width: _anchoDeTarjeta,
      padding: _rellenoDeTarjeta,
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.borde),
        borderRadius: BorderRadius.circular(MedidasMaat.radio),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacion,
        children: [
          Text(
            rotulo.toUpperCase(),
            style: TipografiaMaat.encabezado.copyWith(color: tokens.tenue),
          ),
          valor,
        ],
      ),
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra(this.monto);

  final Decimal monto;

  @override
  Widget build(BuildContext context) {
    return Text(
      formatearMonto(monto),
      style: TipografiaMaat.cifraResumen.copyWith(color: context.tokens.texto),
    );
  }
}
