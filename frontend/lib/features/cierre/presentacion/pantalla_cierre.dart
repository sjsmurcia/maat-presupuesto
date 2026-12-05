import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/foto_del_mes.dart';
import 'package:material_symbols_icons/symbols.dart';

const _relleno = EdgeInsets.all(MedidasMaat.margenLateral);

/// El cierre del mes: la foto del mes abierto. El título se ve siempre,
/// también antes de elegir la empresa.
class PantallaCierre extends StatelessWidget {
  const PantallaCierre({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MaatCabecera(titulo: 'Cierre del mes'),
        Expanded(
          child: ConEmpresa(
            pantalla: (empresa) => switch (empresa.ejercicioActual) {
              final anio? => _Cierre(empresa: empresa.id, anio: anio),
              null => const _SinEjercicio(),
            },
          ),
        ),
      ],
    );
  }
}

class _Cierre extends ConsumerWidget {
  const _Cierre({required this.empresa, required this.anio});

  final String empresa;
  final int anio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mes = ref.watch(mesElegidoProvider);
    return _Contenido((empresa: empresa, anio: anio, mes: mes));
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido(this.mes);

  final MesDelCierre mes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(vistaDelMesProvider(mes))) {
      AsyncData(:final value) => FotoDelMes(vista: value, anio: mes.anio),
      AsyncError(:final error) => _FalloDeCarga(error),
      _ => const Align(
        alignment: Alignment.topCenter,
        child: LinearProgressIndicator(),
      ),
    };
  }
}

class _FalloDeCarga extends StatelessWidget {
  const _FalloDeCarga(this.error);

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _relleno,
      child: MaatEstado(
        icono: Symbols.error,
        titulo: 'No se pudo cargar la foto del mes',
        cuerpo: switch (error) {
          ErrorDeApi(:final mensaje) => mensaje,
          _ => 'La API no respondió.',
        },
      ),
    );
  }
}

class _SinEjercicio extends StatelessWidget {
  const _SinEjercicio();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: _relleno,
      child: MaatEstado(
        icono: Symbols.event_busy,
        titulo: 'Todavía no hay ejercicio',
        cuerpo:
            'El cierre se hace sobre el ejercicio del año, y esta empresa '
            'todavía no lo tiene.',
      ),
    );
  }
}
