import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';

const _universidad = EmpresaElegida(
  id: 'e1',
  nombre: 'Universidad Ejemplo',
  rol: 'Analista de presupuesto',
  permisos: {'catalogo.editar'},
  areas: null,
  ejercicioActual: 2026,
  mesAbierto: 10,
  estadoPresupuesto: 'APROBADO',
);

void main() {
  test('sin iniciar, la sesión es null', () {
    final contenedor = ProviderContainer.test();

    expect(contenedor.read(sesionProvider), isNull);
  });

  test('iniciar guarda el token y el correo, sin empresa', () {
    // Arrange
    final contenedor = ProviderContainer.test();

    // Act
    contenedor
        .read(sesionProvider.notifier)
        .iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu');

    // Assert
    final sesion = contenedor.read(sesionProvider)!;
    expect(sesion.token, 'tk-1');
    expect(sesion.correo, 'analista@ejemplo.edu');
    expect(sesion.empresa, isNull);
  });

  test('elegirEmpresa deja la empresa en la sesión y conserva el token', () {
    // Arrange
    final contenedor = ProviderContainer.test();
    contenedor
        .read(sesionProvider.notifier)
        .iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu');

    // Act
    contenedor.read(sesionProvider.notifier).elegirEmpresa(_universidad);

    // Assert
    final sesion = contenedor.read(sesionProvider)!;
    expect(sesion.empresa, same(_universidad));
    expect(sesion.token, 'tk-1');
  });

  test('elegirEmpresa sin sesión no crea una', () {
    // Arrange
    final contenedor = ProviderContainer.test();

    // Act
    contenedor.read(sesionProvider.notifier).elegirEmpresa(_universidad);

    // Assert
    expect(contenedor.read(sesionProvider), isNull);
  });

  test('renovarToken cambia el token y conserva el correo y la empresa', () {
    // Arrange
    final contenedor = ProviderContainer.test();
    contenedor.read(sesionProvider.notifier)
      ..iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu')
      ..elegirEmpresa(_universidad);

    // Act
    contenedor.read(sesionProvider.notifier).renovarToken('tk-2');

    // Assert
    final sesion = contenedor.read(sesionProvider)!;
    expect(sesion.token, 'tk-2');
    expect(sesion.correo, 'analista@ejemplo.edu');
    expect(sesion.empresa, same(_universidad));
  });

  test('renovarToken sin sesión no crea una', () {
    // Arrange
    final contenedor = ProviderContainer.test();

    // Act
    contenedor.read(sesionProvider.notifier).renovarToken('tk-2');

    // Assert
    expect(contenedor.read(sesionProvider), isNull);
  });

  test('cerrar vuelve la sesión a null', () {
    // Arrange
    final contenedor = ProviderContainer.test();
    contenedor.read(sesionProvider.notifier)
      ..iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu')
      ..elegirEmpresa(_universidad);

    // Act
    contenedor.read(sesionProvider.notifier).cerrar();

    // Assert
    expect(contenedor.read(sesionProvider), isNull);
  });

  test(
    'elegirEmpresa deja el id de la empresa en la memoria de la pestaña',
    () {
      // Arrange
      final contenedor = ProviderContainer.test();
      contenedor
          .read(sesionProvider.notifier)
          .iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu');

      // Act
      contenedor.read(sesionProvider.notifier).elegirEmpresa(_universidad);

      // Assert
      expect(contenedor.read(memoriaDeLaPestanaProvider).leerEmpresa(), 'e1');
    },
  );

  test('elegirEmpresa sin sesión no deja nada en la memoria de la pestaña', () {
    // Arrange
    final contenedor = ProviderContainer.test();

    // Act
    contenedor.read(sesionProvider.notifier).elegirEmpresa(_universidad);

    // Assert
    expect(contenedor.read(memoriaDeLaPestanaProvider).leerEmpresa(), isNull);
  });

  test('cerrar hace que la pestaña olvide la empresa', () {
    // Arrange
    final contenedor = ProviderContainer.test();
    contenedor.read(sesionProvider.notifier)
      ..iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu')
      ..elegirEmpresa(_universidad);

    // Act
    contenedor.read(sesionProvider.notifier).cerrar();

    // Assert
    expect(contenedor.read(memoriaDeLaPestanaProvider).leerEmpresa(), isNull);
  });

  test('empresaElegidaProvider es null hasta que se elige la empresa', () {
    // Arrange
    final contenedor = ProviderContainer.test();
    contenedor
        .read(sesionProvider.notifier)
        .iniciar(token: 'tk-1', correo: 'analista@ejemplo.edu');

    // Act
    final antes = contenedor.read(empresaElegidaProvider);
    contenedor.read(sesionProvider.notifier).elegirEmpresa(_universidad);

    // Assert
    expect(antes, isNull);
    expect(contenedor.read(empresaElegidaProvider), _universidad);
  });
}
