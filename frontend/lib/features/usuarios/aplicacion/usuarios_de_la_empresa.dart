import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';

/// Los usuarios de la empresa, con los roles y las áreas que se les pueden
/// dar.
class UsuariosDeLaEmpresa {
  UsuariosDeLaEmpresa({
    required this.usuarios,
    required this.roles,
    required this.areas,
  }) : _nombresDeArea = {for (final area in areas) area.id: area.nombre};

  final List<Usuario> usuarios;
  final List<Rol> roles;
  final List<AreaElegible> areas;
  final Map<String, String> _nombresDeArea;

  /// Las áreas que ve el usuario, por nombre; sin áreas las ve todas (D52).
  String areasDe(Usuario usuario) => switch (usuario.areas) {
    null => 'Todas',
    final ids => ([
      for (final id in ids) _nombresDeArea[id] ?? id,
    ]..sort()).join(', '),
  };
}

/// Lo que muestra la pantalla de usuarios. Pide una cosa tras otra: en
/// paralelo, `.wait` envuelve el `ErrorDeApi`. No reintenta solo: un error
/// de la API no se arregla repitiendo la llamada, así que se muestra y la
/// pantalla ofrece reintentar.
final FutureProviderFamily<UsuariosDeLaEmpresa, String>
usuariosDeLaEmpresaProvider = FutureProvider.autoDispose.family((
  ref,
  empresaId,
) async {
  final api = ref.watch(usuariosApiProvider);
  return UsuariosDeLaEmpresa(
    usuarios: await api.listarUsuarios(empresaId),
    roles: await api.listarRoles(empresaId),
    areas: await api.listarAreas(empresaId),
  );
}, retry: (_, _) => null);
