import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/core/widgets/maat_dialogo_confirmar.dart';
import 'package:maat_presupuesto/core/widgets/maat_pie_de_accion.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/cerrar_mes.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:material_symbols_icons/symbols.dart';

const _anchoDelAviso = 640.0;

/// Solo la foto que mandó la API dice si el mes sigue abierto: la sesión
/// puede traer un mes abierto viejo, por ejemplo si otro usuario lo cerró.
bool _sigueAbierto(AsyncValue<VistaDelMes> vista) => switch (vista) {
  AsyncData(:final value) => !value.foto.estaCerrado,
  _ => false,
};

/// El pie del mes: el botón de cerrar si sigue abierto, y lo que respondió
/// la API al cerrarlo, con el 409 tal cual.
class PieDelCierre extends ConsumerWidget {
  const PieDelCierre({required this.mes, super.key});

  final MesDelCierre mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esAbierto = _sigueAbierto(ref.watch(vistaDelMesProvider(mes)));
    final resultado = ref.watch(cerrarMesProvider);
    final nombre = '${nombreConMayuscula(mes.mes)} ${mes.anio}';
    final aviso = switch (resultado) {
      CierreRechazado(:final mensaje) when resultado.mes == mes.mes =>
        MaatBanner(tono: TonoDeBanner.bloqueo, mensaje: mensaje),
      MesCerrado() when resultado.mes == mes.mes => MaatBanner(
        tono: TonoDeBanner.confirmacion,
        mensaje: '$nombre quedó cerrado.',
      ),
      _ => null,
    };
    if (!esAbierto && aviso == null) return const SizedBox.shrink();
    return MaatPieDeAccion(
      inicio: aviso == null
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _anchoDelAviso),
              child: aviso,
            ),
      acciones: [if (esAbierto) _BotonCerrar(mes)],
    );
  }
}

/// Sin `cierre.ejecutar`, o mientras el cierre va en camino, se ve
/// atenuado: nunca se esconde.
class _BotonCerrar extends ConsumerWidget {
  const _BotonCerrar(this.mes);

  final MesDelCierre mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empresa = ref.watch(empresaElegidaProvider);
    final estaEnCamino = ref.watch(cerrarMesProvider) is CierreEnCamino;
    final puedeCerrar =
        !estaEnCamino && (empresa?.tienePermiso('cierre.ejecutar') ?? false);
    final tokens = context.tokens;
    return Opacity(
      opacity: puedeCerrar ? 1 : MedidasMaat.opacidadDeshabilitado,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, MedidasMaat.botonPie),
          disabledBackgroundColor: tokens.accion,
          disabledForegroundColor: tokens.onAccion,
          disabledMouseCursor: SystemMouseCursors.forbidden,
        ),
        onPressed: puedeCerrar ? () => _cerrar(context, ref) : null,
        icon: const Icon(Symbols.lock),
        label: Text('Cerrar ${nombreDelMes(mes.mes)} ${mes.anio}'),
      ),
    );
  }

  Future<void> _cerrar(BuildContext context, WidgetRef ref) async {
    final nombre = nombreDelMes(mes.mes);
    final confirmado = await confirmarConDialogo(
      context,
      titulo: '¿Cerrar $nombre ${mes.anio}?',
      mensaje:
          'Se aplican las reglas del mes y se guarda la foto del cierre: lo '
          'presupuestado y lo real repartidos, con el área que tiene hoy cada '
          'CeCo.\n\nEsa foto ya no se modifica. Cambiar una regla o un área '
          'después no reescribe $nombre, y su real ya no se puede reemplazar.',
      verbo: 'Cerrar $nombre',
    );
    // Mientras el diálogo estaba abierto, el botón pudo salir de la pantalla.
    if (!confirmado || !context.mounted) return;
    await ref.read(cerrarMesProvider.notifier).cerrar(mes);
  }
}
