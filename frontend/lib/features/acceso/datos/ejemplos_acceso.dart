/// La respuesta de ejemplo del login mientras no hay API, con un usuario
/// ficticio. Responde lo mismo a cualquier correo y contraseña.
const ejemplosAcceso = <String, Object?>{
  '/auth/login': {
    'access_token': 'tk-demo',
    'token_type': 'bearer',
    'expires_in': 900,
  },
};
