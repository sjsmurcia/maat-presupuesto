import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/usuarios_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/dialogo_del_rol.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Lo que se hace con el acceso de un usuario a la empresa. La pantalla ya
/// pide usuarios.editar, así que las acciones no lo vuelven a preguntar.
class AccionesDelUsuario extends ConsumerWidget {
  const AccionesDelUsuario(
    this.usuario, {
    required this.empresaId,
    required this.datos,
    super.key,
  });

  final Usuario usuario;
  final String empresaId;

  /// De donde se eligen el rol y las áreas.
  final UsuariosDeLaEmpresa datos;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      BotonDeFila(
        icono: Symbols.badge,
        ayuda: 'Cambiar el rol de ${usuario.email}',
        alTocar: () => unawaited(_cambiarRol(context, ref)),
      ),
    ],
  );

  /// Si la API lo acepta, la lista se vuelve a pedir con el rol nuevo.
  Future<void> _cambiarRol(BuildContext context, WidgetRef ref) async {
    final api = ref.read(usuariosApiProvider);
    final lista = usuariosDeLaEmpresaProvider(empresaId);
    final esGuardado = await cambiarRolConDialogo(
      context,
      usuario: usuario,
      roles: datos.roles,
      areas: datos.areas,
      guardar: (rolId, areas) => api.cambiarRolYAreas(
        empresaId,
        usuario.id,
        rolId: rolId,
        areas: areas,
      ),
    );
    if (esGuardado && context.mounted) ref.invalidate(lista);
  }
}
