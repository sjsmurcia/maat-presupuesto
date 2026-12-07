import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/destinos.dart';

import '../core/montar_pantalla.dart';

void main() {
  final sinUsuarios = empresaCon(
    permisos: {...permisosDelAnalista}..remove('usuarios.editar'),
  );

  for (final (caso, destino, empresa, esVisible) in [
    ('un destino sin permiso, sin empresa', Destino.cuentas, null, true),
    ('Usuarios, sin empresa', Destino.usuarios, null, false),
    ('Usuarios, sin usuarios.editar', Destino.usuarios, sinUsuarios, false),
    ('Usuarios, con usuarios.editar', Destino.usuarios, empresaDePrueba, true),
  ]) {
    test('esVisiblePara con $caso da $esVisible', () {
      // Act y Assert
      expect(destino.esVisiblePara(empresa), esVisible);
    });
  }

  test('visibles da los del grupo que se ven, en el orden del menú', () {
    // Act
    final catalogos = Destino.visibles(GrupoDeMenu.catalogos, sinUsuarios);
    final administracion = Destino.visibles(
      GrupoDeMenu.administracion,
      sinUsuarios,
    );

    // Assert
    expect(catalogos, [Destino.cuentas, Destino.centros, Destino.reglas]);
    expect(administracion, isEmpty);
  });
}
