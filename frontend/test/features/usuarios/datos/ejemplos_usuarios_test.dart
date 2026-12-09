import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario_nuevo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';

UsuarioNuevo _nuevo(String email) => UsuarioNuevo(
  email: email,
  password: 'dieciseis-letras',
  rolId: 'rol-analista',
  areas: const [],
);

void main() {
  for (final (email, yaTeniaCuenta) in [
    ('otra.empresa@ejemplo.edu', true),
    ('nueva@ejemplo.edu', false),
  ]) {
    test(
      'el alta de ejemplo de $email dice ya tenía cuenta: $yaTeniaCuenta',
      () async {
        // Arrange
        final api = UsuariosApi(ClienteHttpFalso(ejemplosUsuarios));

        // Act
        final alta = await api.darDeAlta(idEmpresaDemo, _nuevo(email));

        // Assert
        expect(alta.yaTeniaCuenta, yaTeniaCuenta);
      },
    );
  }

  test('la lista de ejemplo sigue con los tres usuarios de la demo', () async {
    // Arrange
    final api = UsuariosApi(ClienteHttpFalso(ejemplosUsuarios));

    // Act
    final usuarios = await api.listarUsuarios(idEmpresaDemo);

    // Assert
    expect(
      [for (final usuario in usuarios) usuario.id],
      [
        'usr-analista',
        'usr-responsable',
        'usr-segundo-analista',
      ],
    );
  });

  test('cada usuario de la demo se puede inactivar y reactivar sin la '
      'API', () async {
    // Arrange
    final cliente = ClienteHttpFalso(ejemplosUsuarios);
    final api = UsuariosApi(cliente);

    // Act
    for (final json in usuariosDeEjemplo) {
      final id = json['id']! as String;
      await api.inactivar(idEmpresaDemo, id);
      await api.reactivar(idEmpresaDemo, id);
    }

    // Assert
    expect(cliente.enviados, hasLength(2 * usuariosDeEjemplo.length));
  });

  test(
    'los permisos de ejemplo son los que lleva el administrador de la demo',
    () async {
      // Arrange
      final api = UsuariosApi(ClienteHttpFalso(ejemplosUsuarios));

      // Act
      final permisos = await api.listarPermisos(idEmpresaDemo);
      final roles = await api.listarRoles(idEmpresaDemo);

      // Assert
      final administrador = roles.firstWhere(
        (rol) => rol.codigo == 'administrador',
      );
      expect({
        for (final permiso in permisos) permiso.codigo,
      }, administrador.permisos);
    },
  );
}
