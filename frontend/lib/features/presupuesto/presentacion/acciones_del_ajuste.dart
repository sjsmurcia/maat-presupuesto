import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_dialogo_confirmar.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/revisar_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/dialogo_del_motivo.dart';

const _separacion = 8.0;

/// Lo que se puede hacer con un ajuste, con el permiso que pide (D116) y
/// lo que explica su diálogo.
enum _Accion {
  aprobar(
    'Aprobar',
    'presupuesto.aprobar',
    'El vigente cambia con sus movimientos y el tablero compara contra él. '
        'Un ajuste aprobado no se edita: si hace falta, se anula con otro.',
  ),
  rechazar(
    'Rechazar',
    'presupuesto.aprobar',
    'El vigente no cambia, y el ajuste queda en la lista como rechazado, '
        'con su motivo.',
  ),
  anular(
    'Anular',
    'presupuesto.ajustar',
    'Se registra el mismo ajuste al revés, que queda pendiente: el vigente '
        'vuelve a lo de antes cuando otro usuario apruebe la anulación.',
  );

  const _Accion(this.texto, this.permiso, this.explicacion);

  final String texto;
  final String permiso;
  final String explicacion;

  String get verbo => '$texto el ajuste';
}

/// Lo que ofrece cada estado: el pendiente se revisa, el aprobado se anula
/// (D115) y el rechazado no tiene nada. Si se puede, lo decide la API.
const Map<String, List<_Accion>> _accionesDelEstado = {
  'PENDIENTE': [_Accion.aprobar, _Accion.rechazar],
  'APROBADO': [_Accion.anular],
};

/// Los botones de un ajuste. Sin su permiso, o mientras una revisión va en
/// camino, se ven atenuados: no se esconden (D52).
class AccionesDelAjuste extends ConsumerWidget {
  const AccionesDelAjuste(this.ajuste, {required this.ejercicio, super.key});

  final Ajuste ajuste;
  final EjercicioDeLosAjustes ejercicio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final acciones = _accionesDelEstado[ajuste.estado] ?? const [];
    final empresa = ref.watch(empresaElegidaProvider);
    final estaEnCamino = ref.watch(revisarAjusteProvider) is RevisionEnCamino;
    bool sePuede(_Accion accion) =>
        !estaEnCamino && (empresa?.tienePermiso(accion.permiso) ?? false);
    return Wrap(
      spacing: _separacion,
      children: [
        for (final accion in acciones)
          _Boton(
            accion.texto,
            alTocar: sePuede(accion)
                ? () => unawaited(_revisar(context, ref, accion))
                : null,
          ),
      ],
    );
  }

  /// Aprobar pide confirmarlo; rechazar y anular piden su motivo.
  Future<void> _revisar(
    BuildContext context,
    WidgetRef ref,
    _Accion accion,
  ) async {
    final revision = ref.read(revisarAjusteProvider.notifier);
    if (accion == _Accion.aprobar) {
      final confirmado = await confirmarConDialogo(
        context,
        titulo: '¿${accion.verbo}?',
        mensaje: accion.explicacion,
        verbo: accion.verbo,
      );
      if (confirmado) await revision.aprobar(ejercicio, ajuste.id);
      return;
    }
    final motivo = await pedirMotivoConDialogo(
      context,
      titulo: accion.verbo,
      explicacion: accion.explicacion,
      verbo: accion.verbo,
    );
    if (motivo == null) return;
    final enviar = accion == _Accion.rechazar
        ? revision.rechazar
        : revision.anular;
    await enviar(ejercicio, ajuste.id, motivo: motivo);
  }
}

class _Boton extends StatelessWidget {
  const _Boton(this.texto, {required this.alTocar});

  final String texto;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Opacity(
      opacity: alTocar == null ? MedidasMaat.opacidadDeshabilitado : 1,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, MedidasMaat.botonCabecera),
          foregroundColor: tokens.accion,
          disabledForegroundColor: tokens.accion,
          side: BorderSide(color: tokens.borde),
          disabledMouseCursor: SystemMouseCursors.forbidden,
        ),
        onPressed: alTocar,
        child: Text(texto),
      ),
    );
  }
}
