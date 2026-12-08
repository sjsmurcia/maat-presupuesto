import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tipografia_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
import 'package:maat_presupuesto/core/widgets/envio_del_dialogo.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/lineas_a_mano.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/lineas_a_mano_api.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/campos_de_la_linea.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'presupuesto.editar';
const _mover = 'Mover los meses';
const _borrar = 'Borrar la línea';
const _guardar = 'Guardar los meses';
const _estiloTitulo = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
const _explicacion =
    'Cambia cualquier mes de la línea, por ejemplo para llevar el décimo '
    'cuarto a junio y el aguinaldo a diciembre.';

/// Mover los meses y borrar una línea del borrador (D56 y D59). Sin
/// presupuesto.editar se ven atenuadas: nunca se esconden.
class AccionesDeLaLinea extends ConsumerWidget {
  const AccionesDeLaLinea(
    this.linea, {
    required this.ejercicio,
    required this.empresa,
    super.key,
  });

  final LineaDeDetalle linea;
  final ClaveDelEjercicio ejercicio;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puedeEditar = empresa.tienePermiso(_permisoEditar);
    return Opacity(
      opacity: puedeEditar ? 1 : MedidasMaat.opacidadDeshabilitado,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: _mover,
            icon: const Icon(Symbols.calendar_view_month),
            onPressed: puedeEditar
                ? () => unawaited(_moverLosMeses(context, ref))
                : null,
          ),
          IconButton(
            tooltip: _borrar,
            icon: const Icon(Symbols.delete),
            onPressed: puedeEditar
                ? () => unawaited(_borrarLaLinea(context, ref))
                : null,
          ),
        ],
      ),
    );
  }

  Future<void> _moverLosMeses(BuildContext context, WidgetRef ref) async {
    final movidos = await abrirDialogo<bool>(
      context,
      _DialogoDeLosMeses(linea, ejercicio: ejercicio),
    );
    if ((movidos ?? false) && context.mounted) _recargar(ref);
  }

  Future<void> _borrarLaLinea(BuildContext context, WidgetRef ref) async {
    final api = ref.read(lineasAManoApiProvider);
    final borrada = await confirmarYEnviar(
      context,
      titulo: _borrar,
      mensaje:
          'Se borra «${linea.cuenta} · ${linea.descripcion}» con sus 12 '
          'meses. Aprobado el presupuesto, ya no se podría.',
      verbo: _borrar,
      enviar: () => api.borrar(ejercicio, linea.id),
    );
    if (borrada && context.mounted) _recargar(ref);
  }

  void _recargar(WidgetRef ref) =>
      ref.invalidate(presupuestoProvider(ejercicio));
}

/// Los 12 meses de la línea, como están, para cambiar los que se quiera.
class _DialogoDeLosMeses extends ConsumerStatefulWidget {
  const _DialogoDeLosMeses(this.linea, {required this.ejercicio});

  final LineaDeDetalle linea;
  final EjercicioDeLasLineas ejercicio;

  @override
  ConsumerState<_DialogoDeLosMeses> createState() => _EstadoDeLosMeses();
}

class _EstadoDeLosMeses extends ConsumerState<_DialogoDeLosMeses>
    with EnvioDelDialogo {
  late final List<TextEditingController> _meses = [
    for (final monto in widget.linea.montos)
      TextEditingController(text: formatearMonto(monto)),
  ];

  @override
  void dispose() {
    for (final mes in _meses) {
      mes.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final linea = widget.linea;
    final tenue = TipografiaMaat.celda.copyWith(color: context.tokens.tenue);
    return MarcoDelDialogo(
      children: [
        const Text(_mover, style: _estiloTitulo),
        Text('${linea.cuenta} · ${linea.descripcion}', style: tenue),
        Text(_explicacion, style: tenue),
        DoceMeses(_meses, alCambiar: () => setState(() {})),
        if (rechazo case final rechazo?)
          MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: rechazo),
        BotonesDelDialogo(verbo: _guardar, alConfirmar: _guardarSiEstaListo),
      ],
    );
  }

  /// Null si algún mes no se lee como número: el verbo se ve atenuado.
  VoidCallback? get _guardarSiEstaListo {
    final montos = mesesEscritos([for (final mes in _meses) mes.text]);
    if (montos == null || estaEnviando) return null;
    final api = ref.read(lineasAManoApiProvider);
    return () => unawaited(
      enviar(() => api.moverMeses(widget.ejercicio, widget.linea.id, montos)),
    );
  }
}
