import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/usuarios/aplicacion/roles_de_la_empresa.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';

const _empresa = '/empresas/$idEmpresaDemo';

Future<RolesDeLaEmpresa> _leer(Map<String, Object?> respuestas) async {
  final contenedor = ProviderContainer.test(
    overrides: [
      clienteHttpProvider.overrideWithValue(
        ClienteHttpFalso({...ejemplosUsuarios, ...respuestas}),
      ),
    ],
  );
  final lectura = contenedor.listen(
    rolesDeLaEmpresaProvider(idEmpresaDemo).future,
    (_, _) {},
  );
  return lectura.read();
}

void main() {
  test('con los ejemplos trae los tres roles y los doce permisos', () async {
    // Act
    final datos = await _leer({});

    // Assert
    expect(
      [for (final rol in datos.roles) rol.codigo],
      [
        'administrador',
        'analista',
        'responsable',
      ],
    );
    expect(datos.permisos, hasLength(12));
  });

  test('si la API falla al pedir los permisos, sube el ErrorDeApi con su '
      'mensaje', () {
    // Arrange
    const error = ErrorDeApi(403, 'No tienes el permiso usuarios.editar');

    // Act y Assert
    expect(
      _leer({'$_empresa/permisos': error}),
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
