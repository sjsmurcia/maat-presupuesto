import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/dialogo_de_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/nombres_del_presupuesto.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoAjustar = 'presupuesto.ajustar';

/// «Ajuste presupuestario», en la cabecera del ejercicio aprobado. Sin
/// `presupuesto.ajustar` se ve atenuado: nunca se esconde (D52).
class BotonDeAjuste extends StatelessWidget {
  const BotonDeAjuste({
    required this.presupuesto,
    required this.empresa,
    required this.alRegistrar,
    super.key,
  });

  final PresupuestoEnPantalla presupuesto;
  final EmpresaElegida empresa;

  /// Se llama cuando el ajuste quedó registrado, pendiente de aprobar.
  final VoidCallback alRegistrar;

  @override
  Widget build(BuildContext context) {
    final puedeAjustar = empresa.tienePermiso(_permisoAjustar);
    final tokens = context.tokens;
    return Opacity(
      opacity: puedeAjustar ? 1 : MedidasMaat.opacidadDeshabilitado,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, MedidasMaat.botonCabecera),
          disabledBackgroundColor: tokens.accion,
          disabledForegroundColor: tokens.onAccion,
          disabledMouseCursor: SystemMouseCursors.forbidden,
        ),
        onPressed: puedeAjustar ? () => unawaited(_abrir(context)) : null,
        icon: const Icon(Symbols.swap_horiz),
        label: const Text('Ajuste presupuestario'),
      ),
    );
  }

  Future<void> _abrir(BuildContext context) async {
    final vista = presupuesto.vista;
    final registrado = await registrarAjusteConDialogo(context, (
      ejercicio: (empresaId: empresa.id, anio: vista.anio),
      estado: vista.estado,
      lineas: {
        for (final linea in vista.lineas.map((l) => l.linea))
          linea.id: etiquetaDeLaLinea(linea, presupuesto.areas),
      },
      mesAbierto: empresa.mesAbierto,
    ));
    if (registrado && context.mounted) alRegistrar();
  }
}
