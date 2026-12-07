import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/renombrar_con_dialogo.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/catalogo_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuentas_api.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// Lo que se hace a mano con una cuenta, sin borrarla nunca (D39). Sin
/// catalogo.editar se ve atenuado y no hace nada (D52).
class AccionesDeLaCuenta extends ConsumerWidget {
  const AccionesDeLaCuenta(this.cuenta, {required this.empresa, super.key});

  final Cuenta cuenta;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puedeEditar = empresa.tienePermiso(_permisoEditar);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        BotonDeFila(
          icono: Symbols.edit,
          ayuda: 'Renombrar ${cuenta.codigo}',
          alTocar: puedeEditar
              ? () => unawaited(_renombrar(context, ref))
              : null,
        ),
      ],
    );
  }

  /// El código no se toca: con él se amarran lo real y las líneas (D70).
  Future<void> _renombrar(BuildContext context, WidgetRef ref) async {
    final api = ref.read(cuentasApiProvider);
    final catalogo = catalogoDeCuentasProvider(empresa.id);
    final esRenombrada = await renombrarConDialogo(
      context,
      titulo: 'Renombrar la cuenta ${cuenta.codigo}',
      nombre: cuenta.nombre,
      nota: 'El código no cambia: con él se amarran lo real y las líneas.',
      guardar: (nombre) =>
          api.renombrar(empresa.id, cuenta.codigo, nombre: nombre),
    );
    if (esRenombrada && context.mounted) ref.invalidate(catalogo);
  }
}
