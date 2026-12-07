import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/usuarios/datos/permiso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';

/// Los roles que se le pueden dar a un usuario y todos los permisos que
/// puede llevar un rol, para ver qué deja hacer cada uno (D30).
class RolesDeLaEmpresa {
  const RolesDeLaEmpresa({required this.roles, required this.permisos});

  final List<Rol> roles;
  final List<Permiso> permisos;
}

/// Lo que muestra la pantalla de roles. Como la de usuarios, pide una cosa
/// tras otra para que el `ErrorDeApi` suba sin envolver, y no reintenta
/// sola.
final FutureProviderFamily<RolesDeLaEmpresa, String> rolesDeLaEmpresaProvider =
    FutureProvider.autoDispose.family((ref, empresaId) async {
      final api = ref.watch(usuariosApiProvider);
      return RolesDeLaEmpresa(
        roles: await api.listarRoles(empresaId),
        permisos: await api.listarPermisos(empresaId),
      );
    }, retry: (_, _) => null);
