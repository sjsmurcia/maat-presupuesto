import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/acceso/aplicacion/retomar_sesion.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';

/// El navegador todavía tiene la cookie del refresco.
const _conLaCookie = <String, Object?>{
  ...ejemplosAcceso,
  '/auth/refresh': {
    'access_token': 'tk-nuevo',
    'correo': 'analista@ejemplo.edu',
  },
};

ProviderContainer _contenedor(Map<String, Object?> respuestas) =>
    ProviderContainer.test(
      overrides: [
        clienteHttpProvider.overrideWithValue(ClienteHttpFalso(respuestas)),
      ],
    );

void main() {
  test('sin la cookie del refresco, no hay sesión', () async {
    // Arrange
    final contenedor = _contenedor(ejemplosAcceso);

    // Act
    await contenedor.read(retomarSesionProvider.future);

    // Assert
    expect(contenedor.read(sesionProvider), isNull);
  });

  test('con la cookie, la sesión vuelve con su token y su correo', () async {
    // Arrange
    final contenedor = _contenedor(_conLaCookie);

    // Act
    await contenedor.read(retomarSesionProvider.future);

    // Assert
    final sesion = contenedor.read(sesionProvider)!;
    expect(sesion.token, 'tk-nuevo');
    expect(sesion.correo, 'analista@ejemplo.edu');
    expect(sesion.empresa, isNull);
  });

  test(
    'con la empresa de la pestaña, la sesión vuelve a esa empresa',
    () async {
      // Arrange
      final contenedor = _contenedor(_conLaCookie);
      contenedor.read(memoriaDeLaPestanaProvider).guardarEmpresa(idEmpresaDemo);

      // Act
      await contenedor.read(retomarSesionProvider.future);

      // Assert
      expect(contenedor.read(empresaElegidaProvider)?.id, idEmpresaDemo);
    },
  );

  test(
    'si la empresa de la pestaña ya no es del usuario, la sesión vuelve sin '
    'empresa',
    () async {
      // Arrange
      final contenedor = _contenedor(_conLaCookie);
      contenedor.read(memoriaDeLaPestanaProvider).guardarEmpresa('emp-otra');

      // Act
      await contenedor.read(retomarSesionProvider.future);

      // Assert
      final sesion = contenedor.read(sesionProvider)!;
      expect(sesion.token, 'tk-nuevo');
      expect(sesion.empresa, isNull);
    },
  );
}
