import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/definicion_de_rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuario_nuevo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/usuarios_api.dart';

const _empresa = '/empresas/emp-1';

/// Un usuario como lo manda `GET /empresas/{e}/usuarios`.
Map<String, Object?> _usuario({List<String>? areas, bool activo = true}) => {
  'id': 'u-1',
  'email': 'responsable@ejemplo.edu',
  'rol': {'id': 'r-2', 'codigo': 'responsable', 'nombre': 'Responsable'},
  'areas': areas,
  'activo': activo,
};

const _auditor = DefinicionDeRol(
  nombre: 'Auditor',
  porAreas: true,
  permisos: {'tablero.ver', 'presupuesto.ver'},
);

const _nuevo = UsuarioNuevo(
  email: 'nueva@ejemplo.edu',
  password: 'dieciseis-letras',
  rolId: 'r-2',
  areas: ['a-1'],
);

void main() {
  test(
    'listarUsuarios lee el correo, el rol y si su acceso está activo',
    () async {
      // Arrange
      final api = UsuariosApi(
        ClienteHttpFalso({
          '$_empresa/usuarios': [_usuario(activo: false)],
        }),
      );

      // Act
      final [usuario] = await api.listarUsuarios('emp-1');

      // Assert
      expect(
        (usuario.id, usuario.email, usuario.rolId, usuario.rol, usuario.activo),
        ('u-1', 'responsable@ejemplo.edu', 'r-2', 'Responsable', false),
      );
    },
  );

  for (final (caso, areas) in [
    ('con áreas las trae', ['a-1', 'a-2']),
    ('sin áreas las deja en null: ve todas', null),
  ]) {
    test('listarUsuarios $caso', () async {
      // Arrange
      final api = UsuariosApi(
        ClienteHttpFalso({
          '$_empresa/usuarios': [_usuario(areas: areas)],
        }),
      );

      // Act
      final [usuario] = await api.listarUsuarios('emp-1');

      // Assert
      expect(usuario.areas, areas);
    });
  }

  test(
    'listarRoles lee si es del sistema, si es por áreas y sus permisos',
    () async {
      // Arrange
      final api = UsuariosApi(
        ClienteHttpFalso({
          '$_empresa/roles': [
            {
              'id': 'r-2',
              'codigo': 'responsable',
              'nombre': 'Responsable de área',
              'es_sistema': true,
              'por_areas': true,
              'permisos': ['presupuesto.ver', 'tablero.ver'],
            },
          ],
        }),
      );

      // Act
      final [rol] = await api.listarRoles('emp-1');

      // Assert
      expect(
        (rol.id, rol.codigo, rol.nombre, rol.esSistema, rol.porAreas),
        ('r-2', 'responsable', 'Responsable de área', true, true),
      );
      expect(rol.permisos, {'presupuesto.ver', 'tablero.ver'});
    },
  );

  test('listarAreas lee el id, el código y el nombre de cada área', () async {
    // Arrange
    final api = UsuariosApi(
      ClienteHttpFalso({
        '$_empresa/areas': [
          {
            'id': 'a-1',
            'codigo': 'TI',
            'nombre': 'Tecnología',
            'area_superior_id': null,
            'activa': true,
          },
        ],
      }),
    );

    // Act
    final [area] = await api.listarAreas('emp-1');

    // Assert
    expect((area.id, area.codigo, area.nombre), ('a-1', 'TI', 'Tecnología'));
  });

  test('cambiarRolYAreas manda el rol y las áreas por PATCH', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_empresa/usuarios/u-1': null});
    final api = UsuariosApi(cliente);

    // Act
    await api.cambiarRolYAreas('emp-1', 'u-1', rolId: 'r-2', areas: ['a-1']);

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('PATCH', '$_empresa/usuarios/u-1'));
    expect(enviado.cuerpo, {
      'rol_id': 'r-2',
      'areas': ['a-1'],
    });
  });

  test('listarPermisos lee el código y el nombre de cada permiso', () async {
    // Arrange
    final api = UsuariosApi(
      ClienteHttpFalso({
        '$_empresa/permisos': [
          {
            'codigo': 'usuarios.editar',
            'nombre': 'Administrar los usuarios y sus roles',
          },
        ],
      }),
    );

    // Act
    final [permiso] = await api.listarPermisos('emp-1');

    // Assert
    expect(
      (permiso.codigo, permiso.nombre),
      ('usuarios.editar', 'Administrar los usuarios y sus roles'),
    );
  });

  test('listarPermisos lee si un permiso es solo del sistema, y sin el dato '
      'no lo es', () async {
    // Arrange: el segundo, como lo mandaba la API antes de la D135
    final api = UsuariosApi(
      ClienteHttpFalso({
        '$_empresa/permisos': [
          {
            'codigo': 'empresas.crear',
            'nombre': 'Crear empresas',
            'es_solo_del_sistema': true,
          },
          {'codigo': 'tablero.ver', 'nombre': 'Ver el tablero'},
        ],
      }),
    );

    // Act
    final permisos = await api.listarPermisos('emp-1');

    // Assert
    expect([for (final p in permisos) p.esSoloDelSistema], [true, false]);
  });

  test(
    'darDeAlta manda por POST el correo, la contraseña, el rol y las áreas',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '$_empresa/usuarios': {'ya_tenia_cuenta': false},
      });
      final api = UsuariosApi(cliente);

      // Act
      await api.darDeAlta('emp-1', _nuevo);

      // Assert
      final enviado = cliente.enviados.single;
      expect((enviado.metodo, enviado.ruta), ('POST', '$_empresa/usuarios'));
      expect(enviado.cuerpo, {
        'email': 'nueva@ejemplo.edu',
        'password': 'dieciseis-letras',
        'rol_id': 'r-2',
        'areas': ['a-1'],
      });
    },
  );

  for (final yaTeniaCuenta in [true, false]) {
    test(
      'darDeAlta dice si el correo ya tenía cuenta: $yaTeniaCuenta',
      () async {
        // Arrange
        final api = UsuariosApi(
          ClienteHttpFalso({
            '$_empresa/usuarios': {
              ..._usuario(),
              'ya_tenia_cuenta': yaTeniaCuenta,
            },
          }),
        );

        // Act
        final alta = await api.darDeAlta('emp-1', _nuevo);

        // Assert
        expect(alta.yaTeniaCuenta, yaTeniaCuenta);
      },
    );
  }

  test('inactivar manda un POST a la ruta de inactivar del usuario', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '$_empresa/usuarios/u-1/inactivar': null,
    });
    final api = UsuariosApi(cliente);

    // Act
    await api.inactivar('emp-1', 'u-1');

    // Assert
    final enviado = cliente.enviados.single;
    expect(
      (enviado.metodo, enviado.ruta, enviado.cuerpo),
      ('POST', '$_empresa/usuarios/u-1/inactivar', null),
    );
  });

  test('reactivar manda un POST a la ruta de reactivar del usuario', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '$_empresa/usuarios/u-1/reactivar': null,
    });
    final api = UsuariosApi(cliente);

    // Act
    await api.reactivar('emp-1', 'u-1');

    // Assert
    final enviado = cliente.enviados.single;
    expect(
      (enviado.metodo, enviado.ruta, enviado.cuerpo),
      ('POST', '$_empresa/usuarios/u-1/reactivar', null),
    );
  });

  test('cambiarRolYAreas con un 422 sube el mensaje de la API', () async {
    // Arrange
    const mensaje = 'El rol Responsable es por áreas: elige al menos un área';
    final api = UsuariosApi(
      ClienteHttpFalso({
        '$_empresa/usuarios/u-1': const ErrorDeApi(422, mensaje),
      }),
    );

    // Act y Assert
    await expectLater(
      api.cambiarRolYAreas('emp-1', 'u-1', rolId: 'r-2', areas: []),
      throwsA(isA<ErrorDeApi>().having((e) => e.mensaje, 'mensaje', mensaje)),
    );
  });

  test('crearRol manda el código y lo que define el rol por POST, con los '
      'permisos por código', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_empresa/roles': null});
    final api = UsuariosApi(cliente);

    // Act
    await api.crearRol('emp-1', codigo: 'auditor', definicion: _auditor);

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '$_empresa/roles'));
    expect(enviado.cuerpo, {
      'codigo': 'auditor',
      'nombre': 'Auditor',
      'por_areas': true,
      'permisos': ['presupuesto.ver', 'tablero.ver'],
    });
  });

  test(
    'editarRol manda lo que define el rol por PATCH, sin el código',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({'$_empresa/roles/r-3': null});
      final api = UsuariosApi(cliente);

      // Act
      await api.editarRol('emp-1', 'r-3', _auditor);

      // Assert
      final enviado = cliente.enviados.single;
      expect((enviado.metodo, enviado.ruta), ('PATCH', '$_empresa/roles/r-3'));
      expect(enviado.cuerpo, {
        'nombre': 'Auditor',
        'por_areas': true,
        'permisos': ['presupuesto.ver', 'tablero.ver'],
      });
    },
  );

  test('crearRol con un 409 sube el mensaje de la API', () async {
    // Arrange
    const mensaje = 'Ya hay un rol con el código auditor en esta empresa';
    final api = UsuariosApi(
      ClienteHttpFalso({'$_empresa/roles': const ErrorDeApi(409, mensaje)}),
    );

    // Act
    final crear = api.crearRol(
      'emp-1',
      codigo: 'auditor',
      definicion: _auditor,
    );

    // Assert
    await expectLater(
      crear,
      throwsA(isA<ErrorDeApi>().having((e) => e.mensaje, 'mensaje', mensaje)),
    );
  });
}
