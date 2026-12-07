/// Un usuario que se da de alta en la empresa, para `POST
/// /empresas/{e}/usuarios`. Las áreas van solo si el rol es por áreas
/// (D131); eso lo valida la API, no la pantalla.
class UsuarioNuevo {
  const UsuarioNuevo({
    required this.email,
    required this.password,
    required this.rolId,
    required this.areas,
  });

  final String email;

  /// La contraseña inicial. Si el correo ya tiene cuenta en otra empresa,
  /// la API no la usa: la persona sigue entrando con la suya (D131).
  final String password;
  final String rolId;
  final List<String> areas;

  Map<String, Object?> aJson() => {
    'email': email,
    'password': password,
    'rol_id': rolId,
    'areas': areas,
  };
}
