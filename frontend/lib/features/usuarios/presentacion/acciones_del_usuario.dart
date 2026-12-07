import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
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
        alTocar: () => unawaited(_hacer(context, ref, _cambiarRol)),
      ),
      BotonDeFila(
        icono: Symbols.block,
        ayuda: 'Inactivar el acceso de ${usuario.email}',
        alTocar: usuario.activo
            ? () => unawaited(_hacer(context, ref, _inactivar))
            : null,
      ),
    ],
  );

  /// Hace la [accion] y, si la API la aceptó, vuelve a pedir la lista.
  Future<void> _hacer(
    BuildContext context,
    WidgetRef ref,
    Future<bool> Function(BuildContext context, UsuariosApi api) accion,
  ) async {
    final lista = usuariosDeLaEmpresaProvider(empresaId);
    final esHecha = await accion(context, ref.read(usuariosApiProvider));
    if (esHecha && context.mounted) ref.invalidate(lista);
  }

  Future<bool> _cambiarRol(BuildContext context, UsuariosApi api) =>
      cambiarRolConDialogo(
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

  /// Si es el último que administra los usuarios, el 409 de la API lo dice
  /// en el diálogo.
  Future<bool> _inactivar(BuildContext context, UsuariosApi api) =>
      confirmarYEnviar(
        context,
        titulo: '¿Inactivar el acceso de ${usuario.email}?',
        mensaje:
            'Ya no entra a esta empresa. Su rol y sus áreas se quedan, y su '
            'cuenta también: puede seguir entrando a otras empresas.',
        verbo: 'Inactivar',
        enviar: () => api.inactivar(empresaId, usuario.id),
      );
}
