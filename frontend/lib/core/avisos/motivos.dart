/// Por qué un monto se quedó en su genérico (D12, D45, D82 y D102).
const Map<String, String> _motivos = {
  'SIN_REGLA': 'No tiene regla.',
  'NO_ALCANZA_PARA_LOS_FIJOS':
      'El monto del mes no alcanza para los fijos de su regla.',
  'BASE_SIN_VALORES': 'La base de su regla no tiene valores este mes.',
};

/// El motivo de un aviso como lo lee el usuario; uno que no está aquí se
/// muestra como lo manda la API.
String motivoEnPalabras(String motivo) => _motivos[motivo] ?? motivo;
