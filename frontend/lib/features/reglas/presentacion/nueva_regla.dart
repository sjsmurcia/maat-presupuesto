import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/editor_de_version.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/eleccion_del_gasto.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Lo que hace falta para crear una regla: el ejercicio, el mes abierto y
/// las reglas que ya hay.
typedef _DatosDeLaNueva = ({
  EjercicioDeLaEmpresa ejercicio,
  int mesAbierto,
  ReglasDelEjercicio reglas,
});

/// «Nueva regla»: se elige un gasto sin regla y se abre el editor de su
/// primera versión (D42 y D79). Se atenúa sin mes abierto, porque una
/// versión vale desde un mes abierto, y mientras no llegan las reglas.
class BotonDeNuevaRegla extends ConsumerWidget {
  const BotonDeNuevaRegla(this.empresa, {super.key});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = _datos(ref);
    return AccionAtenuable(
      texto: 'Nueva regla',
      icono: Symbols.add,
      alto: MedidasMaat.botonCabecera,
      alTocar: datos == null ? null : () => unawaited(_crear(context, datos)),
    );
  }

  _DatosDeLaNueva? _datos(WidgetRef ref) {
    final (anio, mesAbierto) = (empresa.ejercicioActual, empresa.mesAbierto);
    if (anio == null || mesAbierto == null) return null;
    final ejercicio = (empresaId: empresa.id, anio: anio);
    return switch (ref.watch(reglasDelEjercicioProvider(ejercicio))) {
      AsyncData(:final value) => (
        ejercicio: ejercicio,
        mesAbierto: mesAbierto,
        reglas: value,
      ),
      _ => null,
    };
  }

  /// Al guardarla, las reglas se vuelven a pedir y la nueva sale en la
  /// lista, bajo su genérico.
  Future<void> _crear(BuildContext context, _DatosDeLaNueva datos) async {
    final gasto = await elegirElGastoConDialogo(
      context,
      empresaId: datos.ejercicio.empresaId,
      conRegla: {
        for (final regla in datos.reglas.reglas)
          (generico: regla.generico, cuenta: regla.cuenta),
      },
    );
    if (gasto == null || !context.mounted) return;
    await crearVersionConDialogo(context, (
      ejercicio: datos.ejercicio,
      mesAbierto: datos.mesAbierto,
      gasto: gasto,
      desde: null,
      nombresDeBases: datos.reglas.nombresDeBases,
    ));
  }
}
