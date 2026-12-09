import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/usuarios_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';

const _empresa = '/empresas/$idEmpresaDemo';

Future<UsuariosDeLaEmpresa> _leer(Map<String, Object?> respuestas) async {
  final contenedor = ProviderContainer.test(
    overrides: [
      clienteHttpProvider.overrideWithValue(
        ClienteHttpFalso({
          ...ejemplosUsuarios,
          '$_empresa/areas': areasDemo,
          ...respuestas,
        }),
      ),
    ],
  );
  final lectura = contenedor.listen(
    usuariosDeLaEmpresaProvider(idEmpresaDemo).future,
    (_, _) {},
  );
  return lectura.read();
}

/// Un usuario como lo manda `GET /empresas/{e}/usuarios`.
Map<String, Object?> _usuario(List<String>? areas) => {
  'id': 'u-1',
  'email': 'responsable@ejemplo.edu',
  'rol': {'id': 'r-2', 'codigo': 'responsable', 'nombre': 'Responsable'},
  'areas': areas,
  'activo': true,
};

void main() {
  test('con los ejemplos trae los usuarios, los roles y las áreas', () async {
    // Act
    final datos = await _leer({});

    // Assert
    expect(
      (datos.usuarios.length, datos.roles.length, datos.areas.length),
      (3, 3, 5),
    );
  });

  for (final (caso, areas, enPalabras) in [
    ('sin áreas, las ve todas', null, 'Todas'),
    (
      'con áreas, van por nombre, en orden y con coma',
      [
        'a0000000-0000-0000-0000-000000000005',
        'a0000000-0000-0000-0000-000000000001',
      ],
      'Administración, Ventas',
    ),
    ('con un área que no está en la lista, deja su id', ['a-x'], 'a-x'),
  ]) {
    test('areasDe $caso', () async {
      // Arrange
      final datos = await _leer({
        '$_empresa/usuarios': [_usuario(areas)],
      });

      // Act
      final texto = datos.areasDe(datos.usuarios.single);

      // Assert
      expect(texto, enPalabras);
    });
  }

  test('si la API responde un error, sube el ErrorDeApi con su mensaje', () {
    // Arrange
    const error = ErrorDeApi(403, 'No tienes el permiso usuarios.editar');

    // Act y Assert
    expect(
      _leer({'$_empresa/roles': error}),
      throwsA(
        isA<ErrorDeApi>().having(
          (e) => e.mensaje,
          'mensaje',
          'No tienes el permiso usuarios.editar',
        ),
      ),
    );
  });
}
