import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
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
              ? () => unawaited(_hacer(context, ref, _renombrar))
              : null,
        ),
        BotonDeFila(
          icono: Symbols.block,
          ayuda: 'Inactivar ${cuenta.codigo}',
          alTocar: puedeEditar && cuenta.activa
              ? () => unawaited(_hacer(context, ref, _inactivar))
              : null,
        ),
      ],
    );
  }

  /// Hace la [accion] y, si la API la aceptó, vuelve a pedir el catálogo.
  Future<void> _hacer(
    BuildContext context,
    WidgetRef ref,
    Future<bool> Function(BuildContext context, CuentasApi api) accion,
  ) async {
    final catalogo = catalogoDeCuentasProvider(empresa.id);
    final esHecha = await accion(context, ref.read(cuentasApiProvider));
    if (esHecha && context.mounted) ref.invalidate(catalogo);
  }

  /// El código no se toca: con él se amarran lo real y las líneas (D70).
  Future<bool> _renombrar(BuildContext context, CuentasApi api) =>
      renombrarConDialogo(
        context,
        titulo: 'Renombrar la cuenta ${cuenta.codigo}',
        nombre: cuenta.nombre,
        nota: 'El código no cambia: con él se amarran lo real y las líneas.',
        guardar: (nombre) =>
            api.renombrar(empresa.id, cuenta.codigo, nombre: nombre),
      );

  /// Sus líneas se quedan (D58). Con cuentas activas debajo, el 409 de la
  /// API las nombra en el diálogo (D123).
  Future<bool> _inactivar(BuildContext context, CuentasApi api) =>
      confirmarYEnviar(
        context,
        titulo: '¿Inactivar la cuenta ${cuenta.codigo}?',
        mensaje:
            '${cuenta.nombre} conserva su historia, pero ya no acepta líneas '
            'nuevas ni real nuevo. No se borra.',
        verbo: 'Inactivar',
        enviar: () => api.inactivar(empresa.id, cuenta.codigo),
      );
}
