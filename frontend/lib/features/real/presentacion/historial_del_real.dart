import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/real/aplicacion/historial_del_real_provider.dart';
import 'package:maat_presupuesto/features/real/datos/carga_del_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/medidas_del_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/textos_del_real.dart';
import 'package:material_symbols_icons/symbols.dart';

const _separacion = 10.0;
const _anchoDelMes = 120.0;
const _anchoDeMovimientos = 100.0;
const _anchoDelEstado = 110.0;
final _fecha = DateFormat('dd/MM/yyyy');
const _sinRespuesta =
    'El servidor no respondió. Vuelve a intentarlo en un momento.';

const Map<bool, (String, TonoDeChip)> _estados = {
  true: ('VIGENTE', TonoDeChip.cuadra),
  false: ('REEMPLAZADO', TonoDeChip.inmutable),
};

/// Las cargas del ejercicio, la vigente y las reemplazadas de cada mes
/// (D41). Solo las ve quien tiene `real.cargar` (D72).
class HistorialDelReal extends StatelessWidget {
  const HistorialDelReal({
    required this.anio,
    required this.puedeVerlo,
    super.key,
  });

  final int anio;
  final bool puedeVerlo;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: margenDeColumna,
      children: [
        Text('Cargas del ejercicio $anio', style: estiloDelSubtitulo),
        const SizedBox(height: _separacion),
        if (puedeVerlo)
          _Cargas(anio: anio)
        else
          const MaatEstado(
            icono: Symbols.lock,
            titulo: 'Sin acceso al historial',
            cuerpo: 'Las cargas las ve quien tiene el permiso real.cargar.',
          ),
        const SizedBox(height: _separacion),
        Text(
          'Mientras el mes está abierto, una carga nueva reemplaza a la '
          'anterior completa, que queda aquí como REEMPLAZADO. Un mes cerrado '
          'no acepta otra carga: su real quedó en la foto del cierre.',
          style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}

class _Cargas extends ConsumerWidget {
  const _Cargas({required this.anio});

  final int anio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(historialDelRealProvider)
        .when(
          data: (cargas) => cargas.isEmpty
              ? const MaatEstado(
                  icono: Symbols.history,
                  titulo: 'Sin cargas',
                  cuerpo: 'Todavía no se cargó el real de ningún mes.',
                )
              : Column(
                  children: [
                    const _Encabezado(),
                    for (final carga in cargas)
                      _FilaDeCarga(carga: carga, anio: anio),
                  ],
                ),
          error: (error, _) => MaatEstado(
            icono: Symbols.error,
            titulo: 'No se pudo leer el historial',
            cuerpo: error is ErrorDeApi ? error.mensaje : _sinRespuesta,
          ),
          loading: () => const LinearProgressIndicator(),
        );
  }
}

/// La reemplazada va en tenue: la que cuenta es la vigente.
class _FilaDeCarga extends StatelessWidget {
  const _FilaDeCarga({required this.carga, required this.anio});

  final CargaDelReal carga;
  final int anio;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tinta = carga.esVigente ? tokens.texto : tokens.tenue;
    final (estado, tono) = _estados[carga.esVigente]!;
    final mes = mesYAnio(carga.mes, anio);
    return _Renglon(
      alto: MedidasMaat.filaDosLineas,
      linea: tokens.bordeVar,
      mes: Text(
        '${mes[0].toUpperCase()}${mes.substring(1)}',
        style: TipografiaMaat.celda,
      ),
      archivo: _Archivo(carga: carga, tinta: tinta),
      movimientos: Text(
        formatearCantidad(carga.movimientos),
        style: TipografiaMaat.monto.copyWith(color: tinta),
      ),
      estado: MaatChip.conTexto(estado, tono),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final estilo = TipografiaMaat.encabezado.copyWith(color: tokens.tenue);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.borde)),
      ),
      child: _Renglon(
        alto: MedidasMaat.encabezadoTabla,
        linea: tokens.borde,
        mes: Text('MES', style: estilo),
        archivo: Text('ARCHIVO', style: estilo),
        movimientos: Text('MOVIMIENTOS', style: estilo),
        estado: Text('ESTADO', style: estilo),
      ),
    );
  }
}

/// Las columnas con sus anchos, las mismas en el encabezado y en las filas.
class _Renglon extends StatelessWidget {
  const _Renglon({
    required this.alto,
    required this.linea,
    required this.mes,
    required this.archivo,
    required this.movimientos,
    required this.estado,
  });

  final double alto;
  final Color linea;
  final Widget mes;
  final Widget archivo;
  final Widget movimientos;
  final Widget estado;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: alto,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: linea)),
      ),
      child: Row(
        spacing: _separacion,
        children: [
          SizedBox(width: _anchoDelMes, child: mes),
          Expanded(child: archivo),
          SizedBox(
            width: _anchoDeMovimientos,
            child: Align(alignment: Alignment.centerRight, child: movimientos),
          ),
          SizedBox(
            width: _anchoDelEstado,
            child: Align(alignment: Alignment.centerLeft, child: estado),
          ),
        ],
      ),
    );
  }
}

/// El archivo y, debajo, quién lo subió y cuándo (D41).
class _Archivo extends StatelessWidget {
  const _Archivo({required this.carga, required this.tinta});

  final CargaDelReal carga;
  final Color tinta;

  @override
  Widget build(BuildContext context) {
    final quien = carga.subidoPor ?? '—';
    final cuando = _fecha.format(carga.subidoEn.toLocal());
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          carga.archivo,
          overflow: TextOverflow.ellipsis,
          style: TipografiaMaat.codigo.copyWith(color: tinta),
        ),
        Text(
          '$quien · $cuando',
          overflow: TextOverflow.ellipsis,
          style: TipografiaMaat.nota.copyWith(color: context.tokens.tenue),
        ),
      ],
    );
  }
}
