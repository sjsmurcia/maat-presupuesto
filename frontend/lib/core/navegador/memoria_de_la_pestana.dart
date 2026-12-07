/// Lo que una pestaña recuerda al recargar: solo el id de la empresa elegida,
/// nunca el token (D129).
abstract interface class MemoriaDeLaPestana {
  String? leerEmpresa();

  /// Con null, la pestaña olvida la empresa.
  void guardarEmpresa(String? id);
}
