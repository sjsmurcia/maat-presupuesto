import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/usuarios/datos/area_elegible.dart';
import 'package:maat_presupuesto/features/usuarios/datos/definicion_de_rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/permiso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario_nuevo.dart';

final usuariosApiProvider = Provider<UsuariosApi>(
  (ref) => UsuariosApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de usuarios y roles de una empresa, que pide
/// `usuarios.editar` (D131). Un error sube como `ErrorDeApi`, con el mensaje
/// que la pantalla muestra tal cual.
class UsuariosApi {
  const UsuariosApi(this._cliente);

  final ClienteHttp _cliente;

  /// Los que tienen un acceso a la empresa, también los inactivos, por
  /// correo.
  Future<List<Usuario>> listarUsuarios(String empresaId) async => [
    for (final json in await _listar('/empresas/$empresaId/usuarios'))
      Usuario.desdeJson(json),
  ];

  /// Los roles activos, por nombre, con sus permisos.
  Future<List<Rol>> listarRoles(String empresaId) async => [
    for (final json in await _listar('/empresas/$empresaId/roles'))
      Rol.desdeJson(json),
  ];

  /// Todos los que puede llevar un rol, por código, con su nombre.
  Future<List<Permiso>> listarPermisos(String empresaId) async => [
    for (final json in await _listar('/empresas/$empresaId/permisos'))
      Permiso.desdeJson(json),
  ];

  /// Las áreas de la empresa, por código, para nombrar las de cada usuario.
  Future<List<AreaElegible>> listarAreas(String empresaId) async => [
    for (final json in await _listar('/empresas/$empresaId/areas'))
      AreaElegible.desdeJson(json),
  ];

  /// Le da a [usuario] acceso a la empresa. Si el correo ya tenía cuenta,
  /// la persona sigue entrando con su contraseña y la inicial no se usa
  /// (D131): la pantalla lo avisa.
  Future<({bool yaTeniaCuenta})> darDeAlta(
    String empresaId,
    UsuarioNuevo usuario,
  ) async {
    final respuesta = await _cliente.enviar(
      '/empresas/$empresaId/usuarios',
      cuerpo: usuario.aJson(),
    );
    final json = respuesta! as Map<String, Object?>;
    return (yaTeniaCuenta: json['ya_tenia_cuenta']! as bool);
  }

  /// Cambia el rol del usuario en la empresa y sus áreas, que van solo si
  /// el rol es por áreas (D131). Si no cabe, la API responde un 422 que
  /// dice por qué.
  Future<void> cambiarRolYAreas(
    String empresaId,
    String usuarioId, {
    required String rolId,
    required List<String> areas,
  }) => _cliente.actualizar(
    '/empresas/$empresaId/usuarios/$usuarioId',
    cuerpo: {'rol_id': rolId, 'areas': areas},
  );

  /// Deja inactivo el acceso del usuario a la empresa; su rol, sus áreas y
  /// su cuenta se quedan. Si es el último que administra los usuarios, la
  /// API responde un 409 que lo dice.
  Future<void> inactivar(String empresaId, String usuarioId) =>
      _cliente.enviar('/empresas/$empresaId/usuarios/$usuarioId/inactivar');

  /// Vuelve a dar el acceso inactivo, con el rol y las áreas que tenía.
  Future<void> reactivar(String empresaId, String usuarioId) =>
      _cliente.enviar('/empresas/$empresaId/usuarios/$usuarioId/reactivar');

  /// Crea un rol propio de la empresa. Si el código ya es de otro rol de la
  /// empresa o de uno del sistema, la API responde un 409 que lo dice.
  Future<void> crearRol(
    String empresaId, {
    required String codigo,
    required DefinicionDeRol definicion,
  }) => _cliente.enviar(
    '/empresas/$empresaId/roles',
    cuerpo: {'codigo': codigo, ...definicion.aJson()},
  );

  /// Cambia un rol propio; el código no cambia. Si «por áreas» cambia y el
  /// rol ya tiene usuarios, o la empresa se quedaría sin quien administre sus
  /// usuarios, la API responde un 409 que dice por qué.
  Future<void> editarRol(
    String empresaId,
    String rolId,
    DefinicionDeRol definicion,
  ) => _cliente.actualizar(
    '/empresas/$empresaId/roles/$rolId',
    cuerpo: definicion.aJson(),
  );

  Future<List<Map<String, Object?>>> _listar(String ruta) async {
    final respuesta = await _cliente.obtener(ruta);
    return (respuesta! as List<Object?>).cast<Map<String, Object?>>();
  }
}
