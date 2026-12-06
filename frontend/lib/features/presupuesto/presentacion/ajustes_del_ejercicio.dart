import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_chip.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ajustes_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/revisar_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/acciones_del_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/nombres_del_presupuesto.dart';
import 'package:material_symbols_icons/symbols.dart';

const _separacion = 12.0;
const _separacionCorta = 4.0;
const _anchoDelMes = 110.0;
const _anchoDelMonto = 116.0;
const _arriba = 24.0;
const _relleno = EdgeInsets.symmetric(vertical: 10);
const _sinConexion = 'Revisa tu conexión y vuelve a intentarlo.';

const Map<String, TonoDeChip> _tonosDelEstado = {
  'PENDIENTE': TonoDeChip.borrador,
  'APROBADO': TonoDeChip.inmutable,
  'RECHAZADO': TonoDeChip.contorno,
};

/// Los ajustes del ejercicio, debajo de las líneas, en el orden en que se
/// registraron: ninguno se borra (D115).
class AjustesDelEjercicio extends ConsumerWidget {
  const AjustesDelEjercicio({
    required this.ejercicio,
    required this.lineas,
    super.key,
  });

  final EjercicioDeLosAjustes ejercicio;

  /// Cada línea por su id, con el texto que se ve.
  final Map<String, String> lineas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MedidasMaat.margenLateral,
        _arriba,
        MedidasMaat.margenLateral,
        _arriba,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _separacion,
        children: [
          const _Titulo(),
          if (ref.watch(revisarAjusteProvider) case RevisionRechazada(
            :final mensaje,
          ))
            MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: mensaje),
          ref
              .watch(ajustesProvider(ejercicio))
              .when(
                data: _lista,
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => _Fallo(error, ejercicio: ejercicio),
              ),
        ],
      ),
    );
  }

  Widget _lista(List<Ajuste> ajustes) {
    if (ajustes.isEmpty) return _Vacio(ejercicio.anio);
    final porId = {for (final ajuste in ajustes) ajuste.id: ajuste};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ajuste in ajustes)
          _Ajuste(
            ajuste,
            anulado: porId[ajuste.anulaId],
            lineas: lineas,
            ejercicio: ejercicio,
          ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo();

  @override
  Widget build(BuildContext context) {
    return Text(
      'AJUSTES DEL EJERCICIO',
      style: TipografiaMaat.encabezado.copyWith(color: context.tokens.tenue),
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio(this.anio);

  final int anio;

  @override
  Widget build(BuildContext context) {
    return MaatEstado(
      icono: Symbols.swap_horiz,
      titulo: 'Todavía no hay ajustes en el ejercicio $anio',
      cuerpo:
          'Un ajuste traslada, sube o baja el presupuesto aprobado. Queda '
          'pendiente hasta que lo apruebe otro usuario.',
    );
  }
}

class _Fallo extends ConsumerWidget {
  const _Fallo(this.error, {required this.ejercicio});

  final Object error;
  final EjercicioDeLosAjustes ejercicio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final error = this.error;
    return MaatEstado(
      icono: Symbols.error,
      titulo: 'No se pudieron cargar los ajustes',
      cuerpo: error is ErrorDeApi ? error.mensaje : _sinConexion,
      acciones: [
        FilledButton(
          onPressed: () => ref.invalidate(ajustesProvider(ejercicio)),
          child: const Text('Reintentar'),
        ),
      ],
    );
  }
}

/// Un ajuste: su estado, su tipo y su motivo, sus movimientos, quién lo
/// registró y lo revisó, y lo que se puede hacer con él.
class _Ajuste extends StatelessWidget {
  const _Ajuste(
    this.ajuste, {
    required this.anulado,
    required this.lineas,
    required this.ejercicio,
  });

  final Ajuste ajuste;

  /// El ajuste que anula, si es una anulación (D115).
  final Ajuste? anulado;
  final Map<String, String> lineas;
  final EjercicioDeLosAjustes ejercicio;

  @override
  Widget build(BuildContext context) {
    final tenue = TipografiaMaat.nota.copyWith(color: context.tokens.tenue);
    return Container(
      padding: _relleno,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tokens.bordeVar)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _separacionCorta,
        children: [
          _Encabezado(ajuste),
          for (final movimiento in ajuste.movimientos)
            _Movimiento(movimiento, lineas: lineas),
          for (final paso in _historiaDelAjuste(ajuste, anulado: anulado))
            Text(paso, style: tenue),
          AccionesDelAjuste(ajuste, ejercicio: ejercicio),
        ],
      ),
    );
  }
}

/// El estado del ajuste, su tipo y su motivo.
class _Encabezado extends StatelessWidget {
  const _Encabezado(this.ajuste);

  final Ajuste ajuste;

  @override
  Widget build(BuildContext context) {
    final tipo = nombresDelTipo[ajuste.tipo] ?? ajuste.tipo;
    return Wrap(
      spacing: _separacion,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        MaatChip.conTexto(
          ajuste.estado,
          _tonosDelEstado[ajuste.estado] ?? TonoDeChip.contorno,
        ),
        Text(
          '$tipo · ${ajuste.motivo}',
          style: TipografiaMaat.celda.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _Movimiento extends StatelessWidget {
  const _Movimiento(this.movimiento, {required this.lineas});

  final MovimientoDeAjuste movimiento;
  final Map<String, String> lineas;

  @override
  Widget build(BuildContext context) {
    final nueva = movimiento.lineaNueva;
    final linea = nueva == null
        ? lineas[movimiento.lineaId] ?? ''
        : '${nueva.cuenta} · ${nueva.descripcion} (línea nueva)';
    return Row(
      children: [
        Expanded(child: Text(linea, style: TipografiaMaat.celda)),
        SizedBox(
          width: _anchoDelMes,
          child: Text(
            nombreConMayuscula(movimiento.mes),
            style: TipografiaMaat.celda,
          ),
        ),
        SizedBox(
          width: _anchoDelMonto,
          child: Text(
            formatearMonto(movimiento.monto),
            textAlign: TextAlign.end,
            style: TipografiaMaat.monto,
          ),
        ),
      ],
    );
  }
}

/// Quién hizo qué con el ajuste, en orden: el que anula, quién lo registró
/// y cuándo, y quién lo aprobó o lo rechazó, con el motivo del rechazo.
List<String> _historiaDelAjuste(Ajuste ajuste, {required Ajuste? anulado}) => [
  if (ajuste.anulaId != null)
    'Anula el ajuste «${anulado?.motivo ?? ajuste.anulaId}»',
  'Registró ${ajuste.registradoPor} el ${_fecha(ajuste.registradoEn)}',
  if (ajuste.aprobadoPor case final quien?) 'Aprobó $quien',
  if (ajuste.rechazadoPor case final quien?)
    'Rechazó $quien: ${ajuste.motivoDelRechazo ?? ''}',
];

/// El día en la zona del usuario, como dd/MM/aaaa.
String _fecha(DateTime momento) {
  final dia = momento.toLocal();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(dia.day)}/${dos(dia.month)}/${dia.year}';
}
