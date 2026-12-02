import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';

/// En un test `Uri.base` no es una página: la URL base se pasa a mano.
const _urlBase = 'http://localhost/api';

void main() {
  test('elegirClienteHttp con falso responde el login de ejemplo', () async {
    // Arrange
    final cliente = elegirClienteHttp('falso', _urlBase);

    // Act
    final respuesta = await cliente.enviar(
      '/auth/login',
      cuerpo: {'email': 'analista@ejemplo.edu', 'password': 'cualquiera'},
    );

    // Assert
    expect(respuesta, {
      'access_token': 'tk-demo',
      'token_type': 'bearer',
      'expires_in': 900,
    });
  });

  for (final modo in ['', 'real']) {
    test('elegirClienteHttp con "$modo" usa la API real', () {
      // Arrange y Act
      final cliente = elegirClienteHttp(modo, _urlBase);

      // Assert
      expect(cliente, isA<ClienteHttpDio>());
    });
  }
}
