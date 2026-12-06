import 'package:maat_presupuesto/core/fechas/meses.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';

/// El ejercicio actual en palabras, para la lista de empresas. El borrador
/// se dice antes que el mes abierto, como en el lienzo.
String describirEjercicio(EmpresaElegida empresa) => switch (empresa) {
  EmpresaElegida(
    ejercicioActual: final int anio,
    estadoPresupuesto: 'BORRADOR',
  ) =>
    'presupuesto $anio en BORRADOR',
  EmpresaElegida(ejercicioActual: final int anio, mesAbierto: final int mes) =>
    '${mesYAnio(mes, anio)} ABIERTO',
  EmpresaElegida(ejercicioActual: final int anio) =>
    '$anio con los 12 meses cerrados',
  _ => 'sin presupuesto todavía',
};
