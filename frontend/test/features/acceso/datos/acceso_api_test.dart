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
}
