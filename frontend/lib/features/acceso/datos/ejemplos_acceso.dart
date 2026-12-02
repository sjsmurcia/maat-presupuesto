/// La respuesta de ejemplo del login para `MP_CLIENTE=falso`, con un token
/// ficticio. Responde lo mismo a cualquier correo y contraseña.
const ejemplosAcceso = <String, Object?>{
  '/auth/login': {
    'access_token': 'tk-demo',
    'token_type': 'bearer',
    'expires_in': 900,
  },
};
