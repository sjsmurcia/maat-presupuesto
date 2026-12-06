const _abreviaturas = [
  'Ene',
  'Feb',
  'Mar',
  'Abr',
  'May',
  'Jun',
  'Jul',
  'Ago',
  'Sep',
  'Oct',
  'Nov',
  'Dic',
];

const _nombres = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

/// «Ene» para el 1: el encabezado de la columna de cada mes.
String abreviaturaDelMes(int mes) => _abreviaturas[mes - 1];

/// «Enero» para el 1: el mes que se elige en el diálogo del ajuste.
String nombreDelMes(int mes) => _nombres[mes - 1];

/// El tipo de un ajuste como lo manda la API, con el nombre que se lee.
const Map<String, String> nombresDelTipo = {
  'TRASLADO': 'Traslado',
  'AUMENTO': 'Aumento',
  'REBAJA': 'Rebaja',
};
