import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/explicacion_de_permisos.dart';

void main() {
  test('cada permiso de la demo tiene su explicación, y ninguno sobra', () {
    // Arrange
    final codigos = {
      for (final permiso
          in ejemplosUsuarios['/empresas/emp-demo/permisos']! as List<Object?>)
        (permiso! as Map<String, Object?>)['codigo']! as String,
    };

    // Act
    final explicados = explicacionDelPermiso.keys.toSet();

    // Assert
    expect(explicados, codigos);
  });
}
