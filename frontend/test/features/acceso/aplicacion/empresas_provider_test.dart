import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/empresas_provider.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

/// Con la sesión iniciada y el provider escuchado, como lo tiene la
/// pantalla: es autoDispose.
ProviderContainer _contenedor(ClienteHttpFalso cliente) {
  final contenedor = ProviderContainer.test(
    overrides: [clienteHttpProvider.overrideWithValue(cliente)],
  )..listen(empresasProvider, (_, _) {});
  contenedor
      .read(sesionProvider.notifier)
      .iniciar(token: 'tk-prueba', correo: 'analista@ejemplo.edu');
  return contenedor;
}

void main() {
  test(
    'empresasProvider al leerse trae las empresas de GET /empresas',
    () async {
      // Arrange
      final contenedor = _contenedor(ClienteHttpFalso(ejemplosAcceso));

      // Act
      final empresas = await contenedor.read(empresasProvider.future);

      // Assert
      expect(empresas.single.empresa.id, idEmpresaDemo);
      expect(empresas.single.empresa.rol, 'Analista de presupuesto');
    },
  );

  for (final (caso, logout) in [
    ('responde', null),
    ('falla', const ErrorDeApi(401, 'Inicia sesión para continuar.')),
  ]) {
    test(
      'cerrarSesion cuando la API $caso le avisa y limpia la sesión',
      () async {
        // Arrange
        final cliente = ClienteHttpFalso({
          ...ejemplosAcceso,
          '/auth/logout': logout,
        });
        final contenedor = _contenedor(cliente);

        // Act
        await contenedor.read(empresasProvider.notifier).cerrarSesion();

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
