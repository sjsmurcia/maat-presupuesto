import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/renombrar_con_dialogo.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/empresas_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/acceso_api.dart';
import 'package:material_symbols_icons/symbols.dart';

const _nota =
    'Quedas como su administrador: ves todas sus áreas y das de alta a su '
    'gente.';

/// «Nueva empresa»: la crea un administrador, que queda como el suyo
/// (D135). Si la API la acepta, la lista se vuelve a pedir con la nueva.
class BotonDeNuevaEmpresa extends ConsumerWidget {
  const BotonDeNuevaEmpresa({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Nueva empresa',
    icono: Symbols.add,
    esSecundaria: true,
    alTocar: () => unawaited(_crear(context, ref)),
  );

  Future<void> _crear(BuildContext context, WidgetRef ref) async {
    final api = ref.read(accesoApiProvider);
    final esCreada = await renombrarConDialogo(
      context,
      titulo: 'Nueva empresa',
      nombre: '',
      nota: _nota,
      verbo: 'Crear la empresa',
      guardar: api.crearEmpresa,
    );
    if (!esCreada || !context.mounted) return;
    ref.invalidate(empresasProvider);
  }
}
