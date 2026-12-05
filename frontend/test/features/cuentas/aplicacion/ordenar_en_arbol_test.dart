import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/ordenar_en_arbol.dart';

/// (código, superior): lo mínimo que necesita el árbol.
typedef _Nodo = (String, String?);

List<(String, int)> _ordenar(List<_Nodo> nodos) => [
  for (final fila in ordenarEnArbol<_Nodo>(
    nodos,
    clave: (nodo) => nodo.$1,
    superior: (nodo) => nodo.$2,
  ))
    (fila.elemento.$1, fila.nivel),
];

void main() {
  test(
    'ordenarEnArbol pone a cada hijo debajo de su superior, con su nivel',
    () {
      // Arrange: los hijos llegan antes que su superior
      const nodos = <_Nodo>[
        ('5101', '51'),
        ('4', null),
        ('51', '5'),
        ('5', null),
        ('4101', '4'),
      ];

      // Act
      final filas = _ordenar(nodos);

      // Assert
      expect(filas, [
        ('4', 0),
        ('4101', 1),
        ('5', 0),
        ('51', 1),
        ('5101', 2),
      ]);
    },
  );

  test('ordenarEnArbol con un superior que no llegó lo deja como raíz', () {
    // Act
    final filas = _ordenar(const [('5', null), ('6101', '6')]);

    // Assert
    expect(filas, [('5', 0), ('6101', 0)]);
  });
}
