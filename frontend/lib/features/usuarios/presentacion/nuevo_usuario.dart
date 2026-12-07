import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/usuarios_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/dialogo_de_alta.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Lo que la pantalla avisa después del alta: null si el correo era nuevo.
typedef AlDarDeAlta = void Function(String? aviso);

/// «Nuevo usuario»: le da a un correo acceso a la empresa (D131). Se atenúa
/// mientras no llegan los roles y las áreas de donde se eligen.
class BotonDeNuevoUsuario extends ConsumerWidget {
  const BotonDeNuevoUsuario({
    required this.empresaId,
    required this.datos,
    required this.alDarDeAlta,
    super.key,
  });

  final String empresaId;
  final UsuariosDeLaEmpresa? datos;
  final AlDarDeAlta alDarDeAlta;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Nuevo usuario',
    icono: Symbols.person_add,
    alto: MedidasMaat.botonCabecera,
    esSecundaria: true,
    alTocar: switch (datos) {
      final datos? => () => unawaited(_darDeAlta(context, ref, datos)),
      null => null,
    },
  );

  /// Si la API lo acepta, la lista se vuelve a pedir con el usuario nuevo.
  Future<void> _darDeAlta(
    BuildContext context,
    WidgetRef ref,
    UsuariosDeLaEmpresa datos,
  ) async {
    final api = ref.read(usuariosApiProvider);
    String? aviso;
    final esDadoDeAlta = await darDeAltaConDialogo(
      context,
      roles: datos.roles,
      areas: datos.areas,
      darDeAlta: (usuario) async {
        final alta = await api.darDeAlta(empresaId, usuario);
        aviso = alta.yaTeniaCuenta ? _yaTeniaCuenta(usuario.email) : null;
      },
    );
    if (!esDadoDeAlta || !context.mounted) return;
    ref.invalidate(usuariosDeLaEmpresaProvider(empresaId));
    alDarDeAlta(aviso);
  }
}

String _yaTeniaCuenta(String email) =>
    '$email ya tenía cuenta: recibió el acceso a esta empresa y sigue '
    'entrando con su contraseña. La contraseña inicial no se usó.';
