import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero.dart';

/// Un rango por sus meses, como un período (D57): «sep–oct», u «octubre» si
/// es de un solo mes.
String rotuloDeMeses(MesesDelRango meses) {
  final (:desde, :hasta) = meses;
  return desde == hasta
      ? nombreDelMes(hasta)
      : '${mesCorto(desde)}–${mesCorto(hasta)}';
}
