import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ciclo_del_ejercicio.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ciclo_api.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Crear el ejercicio y aprobarlo piden lo mismo que la API.
const _permisoEditar = 'presupuesto.editar';
const _permisoAprobar = 'presupuesto.aprobar';

const _alAprobar =
    'Se aprueba completo, una vez al año. Desde ahí el original ya no se '
    'edita: lo que cambie entra como ajuste presupuestario, y los períodos '
    'quedan fijos.';

/// «Crear el ejercicio» del año de hoy, cuando todavía no existe (D55 y
/// D61). Sin presupuesto.editar se ve atenuado: nunca se esconde (D52).
class BotonDeCrearEjercicio extends ConsumerWidget {
  const BotonDeCrearEjercicio({required this.empresa, super.key});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anio = ref.watch(anioDeHoyProvider);
    return AccionAtenuable(
      texto: 'Crear el ejercicio $anio',
      icono: Symbols.add,
      alTocar: empresa.tienePermiso(_permisoEditar)
          ? () => unawaited(_crear(context, ref, anio))
          : null,
    );
  }

  /// Al crearlo, la sesión toma el ejercicio actual que dice la API y la
  /// pantalla pasa sola a su presupuesto.
  Future<void> _crear(BuildContext context, WidgetRef ref, int anio) {
    final api = ref.read(cicloApiProvider);
    final sesion = ref.read(sesionProvider.notifier);
    return confirmarYEnviar(
      context,
      titulo: 'Crear el ejercicio $anio',
      mensaje:
          'El ejercicio $anio va de enero a diciembre y empieza en borrador: '
          'después defines sus períodos y cargas sus líneas de detalle.',
      verbo: 'Crear el ejercicio',
      enviar: () async {
        await api.crearEjercicio(empresaId: empresa.id, anio: anio);
        sesion.elegirEmpresa(await api.ponerAlDia(empresa));
      },
    );
  }
}

/// «Aprobar el presupuesto» del borrador, con confirmación: no tiene vuelta
/// (D31). Si falta una línea o los períodos, la API lo rechaza (D60) y el
/// diálogo muestra su mensaje. Sin presupuesto.aprobar se ve atenuado.
class BotonDeAprobar extends ConsumerWidget {
  const BotonDeAprobar({
    required this.ejercicio,
    required this.empresa,
    super.key,
  });

  final ClaveDelEjercicio ejercicio;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AccionAtenuable(
      texto: 'Aprobar el presupuesto',
      icono: Symbols.task_alt,
      alto: MedidasMaat.botonCabecera,
      alTocar: empresa.tienePermiso(_permisoAprobar)
          ? () => unawaited(_aprobar(context, ref))
          : null,
    );
  }

  Future<void> _aprobar(BuildContext context, WidgetRef ref) async {
    final api = ref.read(cicloApiProvider);
    final aprobado = await confirmarYEnviar(
      context,
      titulo: 'Aprobar el presupuesto ${ejercicio.anio}',
      mensaje: _alAprobar,
      verbo: 'Aprobar',
      enviar: () =>
          api.aprobar(empresaId: ejercicio.empresaId, anio: ejercicio.anio),
    );
    if (aprobado && context.mounted) {
      ref.invalidate(presupuestoProvider(ejercicio));
    }
  }
}
