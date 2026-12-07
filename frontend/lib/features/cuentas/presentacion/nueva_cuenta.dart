import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/catalogo_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuentas_api.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/dialogo_de_cuenta_nueva.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// «Nueva cuenta»: agrega una a mano, después del archivo (D39). Sin
/// catalogo.editar se ve atenuada: nunca se esconde (D52).
class BotonDeNuevaCuenta extends ConsumerWidget {
  const BotonDeNuevaCuenta({
    required this.empresa,
    required this.cuentas,
    super.key,
  });

  final EmpresaElegida empresa;

  /// El catálogo de hoy, de donde se elige la cuenta superior.
  final List<EnArbol<Cuenta>> cuentas;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Nueva cuenta',
    icono: Symbols.add,
    alto: MedidasMaat.botonCabecera,
    esSecundaria: true,
    alTocar: empresa.tienePermiso(_permisoEditar)
        ? () => unawaited(_agregar(context, ref))
        : null,
  );

  /// Al agregarla, el catálogo se vuelve a pedir con la cuenta nueva.
  Future<void> _agregar(BuildContext context, WidgetRef ref) async {
    final api = ref.read(cuentasApiProvider);
    final catalogo = catalogoDeCuentasProvider(empresa.id);
    final esAgregada = await agregarCuentaConDialogo(
      context,
      cuentas: cuentas,
      agregar: (cuenta) => api.agregar(empresa.id, cuenta),
    );
    if (esAgregada && context.mounted) ref.invalidate(catalogo);
  }
}
