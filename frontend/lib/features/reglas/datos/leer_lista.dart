/// Lee una lista JSON de objetos con [leer], que arma el modelo de cada uno.
List<T> leerLista<T>(Object? json, T Function(Map<String, Object?>) leer) => [
  for (final objeto in json! as List<Object?>)
    leer(objeto! as Map<String, Object?>),
];
