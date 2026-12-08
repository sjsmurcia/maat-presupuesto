/// La empresa en la que se trabaja, tal como la manda `GET /empresas`. Su
/// `id` va en cada ruta `/empresas/{id}/…`, y la base (RLS) impide ver otra.
class EmpresaElegida {
  const EmpresaElegida({
    required this.id,
    required this.nombre,
    required this.rol,
    required this.permisos,
    required this.areas,
    required this.ejercicioActual,
    required this.mesAbierto,
    required this.estadoPresupuesto,
  });

  final String id;
  final String nombre;

  /// El nombre del rol del usuario en esta empresa, solo para mostrarlo: las
  /// pantallas preguntan por el permiso (D30).
  final String rol;

  final Set<String> permisos;

  /// Las áreas que el usuario ve; null quiere decir todas.
  final List<String>? areas;

  /// El ejercicio del año de hoy, o null si todavía no existe (D61).
  final int? ejercicioActual;

  /// El mes abierto del ejercicio actual, de 1 a 12, como lo manda la API;
  /// null si no hay ejercicio o si sus 12 meses están cerrados.
  final int? mesAbierto;

  /// `BORRADOR` o `APROBADO`; null si no hay ejercicio actual.
  final String? estadoPresupuesto;

  /// La pantalla pregunta por el permiso, nunca por el nombre del rol.
  bool tienePermiso(String codigo) => permisos.contains(codigo);

  /// La misma empresa con el ejercicio actual que trae otra vez
  /// `GET /empresas`, como después de crearlo (D61).
  EmpresaElegida conEjercicio({
    required int? ejercicioActual,
    required int? mesAbierto,
    required String? estadoPresupuesto,
  }) => EmpresaElegida(
    id: id,
    nombre: nombre,
    rol: rol,
    permisos: permisos,
    areas: areas,
    ejercicioActual: ejercicioActual,
    mesAbierto: mesAbierto,
    estadoPresupuesto: estadoPresupuesto,
  );
}

/// Quién entró y en qué empresa trabaja. El token vive solo en memoria: al
/// recargar la página, la app lo renueva con la cookie (D54 y D129).
class Sesion {
  const Sesion({required this.token, required this.correo, this.empresa});

  final String token;
  final String correo;
  final EmpresaElegida? empresa;

  Sesion conEmpresa(EmpresaElegida empresa) =>
      Sesion(token: token, correo: correo, empresa: empresa);

  Sesion conToken(String token) =>
      Sesion(token: token, correo: correo, empresa: empresa);
}
