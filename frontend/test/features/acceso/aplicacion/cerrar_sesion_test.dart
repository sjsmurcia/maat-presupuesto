import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/cerrar_sesion.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

void main() {
  for (final (caso, logout) in [
    ('responde', null),
    ('falla', const ErrorDeApi(401, 'Inicia sesión para continuar.')),
  ]) {
    test(
      'cerrar sesión cuando la API $caso le avisa y limpia la sesión',
      () async {
        // Arrange
        final cliente = ClienteHttpFalso({
          ...ejemplosAcceso,
          '/auth/logout': logout,
        });
        final contenedor = ProviderContainer.test(
          overrides: [clienteHttpProvider.overrideWithValue(cliente)],
        );
        contenedor
            .read(sesionProvider.notifier)
            .iniciar(token: 'tk-prueba', correo: 'analista@ejemplo.edu');

        // Act
        await contenedor.read(cerrarSesionProvider)();

        // Assert: el logout va sin cuerpo; el refresco viaja en la cookie.
        final enviado = cliente.enviados.single;
        expect(enviado.metodo, 'POST');
        expect(enviado.ruta, '/auth/logout');
        expect(enviado.cuerpo, isNull);
        expect(contenedor.read(sesionProvider), isNull);
      },
    );
  }
}
