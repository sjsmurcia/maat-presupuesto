import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

const _correo = 'analista@ejemplo.edu';

void main() {
  test('el login de ejemplo con la contraseña incorrecta responde el 401', () {
    // Arrange
    final cliente = ClienteHttpFalso(ejemplosAcceso);

    // Act y Assert
    expect(
      () => cliente.enviar(
        '/auth/login',
        cuerpo: {'email': _correo, 'password': 'incorrecta'},
      ),
      throwsA(
        isA<ErrorDeApi>()
            .having((e) => e.codigo, 'codigo', 401)
            .having(
              (e) => e.mensaje,
              'mensaje',
              'El correo o la contraseña no coinciden. Revisa los dos y '
                  'vuelve a intentarlo.',
            ),
      ),
    );
  });

  test('el login de ejemplo con otra contraseña entra con el token', () async {
    // Arrange
    final cliente = ClienteHttpFalso(ejemplosAcceso);

    // Act
    final respuesta = await cliente.enviar(
      '/auth/login',
      cuerpo: {'email': _correo, 'password': 'cualquiera'},
    );

    // Assert
    expect(respuesta, {
      'access_token': 'tk-demo',
      'token_type': 'bearer',
      'expires_in': 900,
    });
  });
}
