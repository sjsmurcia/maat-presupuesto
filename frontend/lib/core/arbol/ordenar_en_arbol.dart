/// Un elemento de un catálogo con su nivel en el árbol: 0 es la raíz.
typedef EnArbol<T> = ({T elemento, int nivel});

/// Pone cada elemento debajo de su superior, con su nivel, para pintar el
/// árbol con sangría. Las hermanas quedan en el orden en que llegaron, y uno
/// cuyo superior no está en la lista queda como raíz, para no perderlo.
List<EnArbol<T>> ordenarEnArbol<T>(
  List<T> elementos, {
  required String Function(T elemento) clave,
  required String? Function(T elemento) superior,
}) {
  final claves = {for (final elemento in elementos) clave(elemento)};
  final hijos = <String?, List<T>>{};
  for (final elemento in elementos) {
    final suyo = superior(elemento);
    (hijos[claves.contains(suyo) ? suyo : null] ??= []).add(elemento);
  }
  List<EnArbol<T>> bajar(String? desde, int nivel) => [
    for (final elemento in hijos[desde] ?? <T>[]) ...[
      (elemento: elemento, nivel: nivel),
      ...bajar(clave(elemento), nivel + 1),
    ],
  ];
  return bajar(null, 0);
}
