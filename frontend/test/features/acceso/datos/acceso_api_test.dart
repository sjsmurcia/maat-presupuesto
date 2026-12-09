import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/acceso/datos/acceso_api.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

void main() {
  test(
    'cambiar la contraseña manda la actual y la nueva a /auth/password',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso(ejemplosAcceso);

      // Act
      await AccesoApi(
        cliente,
      ).cambiarContrasena(actual: 'la-de-hoy', nueva: 'una-contraseña-nueva');

      // Assert
      final enviado = cliente.enviados.single;
      expect((enviado.metodo, enviado.ruta), ('POST', '/auth/password'));
      expect(enviado.cuerpo, {
        'actual': 'la-de-hoy',
        'nueva': 'una-contraseña-nueva',
      });
    },
  );

  test('crear una empresa manda su nombre por POST a /empresas y la lee '
      'con quien la creó como su administrador', () async {
    // Arrange
    final cliente = ClienteHttpFalso(ejemplosAcceso);

    // Act
    final creada = await AccesoApi(cliente).crearEmpresa('Empresa Nueva');

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '/empresas'));
    expect(enviado.cuerpo, {'nombre': 'Empresa Nueva'});
    expect(
      (creada.empresa.nombre, creada.empresa.rol, creada.empresa.areas),
      ('Empresa Nueva', 'Administrador', null),
    );
    expect(creada.empresa.permisos, contains('empresas.crear'));
  });
}
