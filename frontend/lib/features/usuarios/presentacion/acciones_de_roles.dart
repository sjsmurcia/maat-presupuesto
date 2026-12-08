import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/roles_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/permiso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/dialogo_de_rol_propio.dart';
import 'package:material_symbols_icons/symbols.dart';

/// «Nuevo rol»: crea un rol propio de la empresa (MP-1, comentario 10379).
/// Se atenúa mientras no llegan los permisos de donde se eligen.
class BotonDeNuevoRol extends ConsumerWidget {
  const BotonDeNuevoRol({
    required this.empresaId,
    required this.datos,
    super.key,
  });

  final String empresaId;
  final RolesDeLaEmpresa? datos;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Nuevo rol',
    icono: Symbols.add,
    alto: MedidasMaat.botonCabecera,
    esSecundaria: true,
    alTocar: switch (datos) {
      final datos? => () => unawaited(_crear(context, ref, datos.permisos)),
      null => null,
    },
  );

  /// Si la API lo acepta, los roles se vuelven a pedir con el nuevo.
  Future<void> _crear(
    BuildContext context,
    WidgetRef ref,
    List<Permiso> permisos,
  ) async {
    final api = ref.read(usuariosApiProvider);
    final esCreado = await crearRolConDialogo(
      context,
      permisos: permisos,
      crear: (codigo, definicion) =>
          api.crearRol(empresaId, codigo: codigo, definicion: definicion),
    );
    if (!esCreado || !context.mounted) return;
    ref.invalidate(rolesDeLaEmpresaProvider(empresaId));
  }
}

/// El lápiz en la columna de un rol propio; los del sistema no lo llevan,
/// porque no se editan.
class BotonDeEditarRol extends ConsumerWidget {
  const BotonDeEditarRol({
    required this.empresaId,
    required this.rol,
    required this.permisos,
    super.key,
  });

  final String empresaId;
  final Rol rol;
  final List<Permiso> permisos;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BotonDeFila(
    icono: Symbols.edit,
    ayuda: 'Editar el rol ${rol.nombre}',
    alTocar: () => unawaited(_editar(context, ref)),
  );

  Future<void> _editar(BuildContext context, WidgetRef ref) async {
    final api = ref.read(usuariosApiProvider);
    final esGuardado = await editarRolConDialogo(
      context,
      rol: rol,
      permisos: permisos,
      guardar: (definicion) => api.editarRol(empresaId, rol.id, definicion),
    );
    if (!esGuardado || !context.mounted) return;
    ref.invalidate(rolesDeLaEmpresaProvider(empresaId));
  }
}
