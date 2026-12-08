import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/renombrar_con_dialogo.dart';
import 'package:maat_presupuesto/features/bases/aplicacion/bases_del_ejercicio.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';
import 'package:maat_presupuesto/features/bases/datos/bases_de_reparto_api.dart';
import 'package:maat_presupuesto/features/bases/presentacion/dialogo_de_version.dart';
import 'package:material_symbols_icons/symbols.dart';

/// «Nueva base»: le pone nombre a una base, que todavía no tiene valores
/// (D44). Si la API la acepta, la lista se vuelve a pedir.
class BotonDeNuevaBase extends ConsumerWidget {
  const BotonDeNuevaBase(this.ejercicio, {super.key});

  final EjercicioDeLaEmpresa ejercicio;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Nueva base',
    icono: Symbols.add,
    alto: MedidasMaat.botonCabecera,
    alTocar: () => unawaited(_crear(context, ref)),
  );

  Future<void> _crear(BuildContext context, WidgetRef ref) async {
    final api = ref.read(basesDeRepartoApiProvider);
    final esCreada = await renombrarConDialogo(
      context,
      titulo: 'Nueva base',
      nombre: '',
      nota: 'Después se cargan sus valores con «Nueva versión».',
      verbo: 'Crear la base',
      guardar: (nombre) => api.crearBase(ejercicio.empresaId, nombre),
    );
    if (!esCreada || !context.mounted) return;
    ref.invalidate(basesDelEjercicioProvider(ejercicio));
  }
}

/// «Nueva versión» de una base, desde el mes abierto o uno posterior (D79
/// y D84). Se atenúa sin mes abierto o mientras no llegan los centros.
class BotonDeNuevaVersion extends ConsumerWidget {
  const BotonDeNuevaVersion(
    this.base, {
    required this.ejercicio,
    required this.mesAbierto,
    super.key,
  });

  final BaseDeReparto base;
  final EjercicioDeLaEmpresa ejercicio;
  final int? mesAbierto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final centros = ref.watch(centrosQueRecibenProvider(ejercicio.empresaId));
    return AccionAtenuable(
      texto: 'Nueva versión',
      icono: Symbols.add,
      esSecundaria: true,
      alTocar: switch ((centros.value, mesAbierto)) {
        (final centros?, final int mes) => () => unawaited(
          _cargar(context, ref, centros, mes),
        ),
        _ => null,
      },
    );
  }

  Future<void> _cargar(
    BuildContext context,
    WidgetRef ref,
    List<CentroQueRecibe> centros,
    int mesAbierto,
  ) async {
    final api = ref.read(basesDeRepartoApiProvider);
    final (:empresaId, :anio) = ejercicio;
    final esGuardada = await cargarVersionConDialogo(
      context,
      base: base,
      centros: centros,
      mesAbierto: mesAbierto,
      guardar: (mes, valores) => api.cargarVersion(
        empresaId,
        anio,
        base.id,
        mesDesde: mes,
        valores: valores,
      ),
    );
    if (!esGuardada || !context.mounted) return;
    ref.invalidate(basesDelEjercicioProvider(ejercicio));
  }
}
