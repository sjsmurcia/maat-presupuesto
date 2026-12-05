import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';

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

const _letrasDelCorto = 3;

/// El nombre de un mes, de 1 a 12: «Octubre».
String nombreDelMes(int mes) => _nombres[mes - 1];

/// Un rango por sus meses, como un período (D57): «sep–oct», u «octubre» si
/// es de un solo mes.
String rotuloDeMeses(MesesDelRango meses) {
  final (:desde, :hasta) = meses;
  return desde == hasta
      ? nombreDelMes(hasta).toLowerCase()
      : '${_corto(desde)}–${_corto(hasta)}';
}

String _corto(int mes) =>
    nombreDelMes(mes).substring(0, _letrasDelCorto).toLowerCase();
