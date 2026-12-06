import 'package:maat_presupuesto/core/sesion/sesion.dart';

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// El mes como lo escribe el lienzo: «octubre 2026». El mes va de 1 a 12.
String nombrarMes(int mes, int anio) => '${_meses[mes - 1]} $anio';

/// El ejercicio actual en palabras, para la lista de empresas. El borrador
/// se dice antes que el mes abierto, como en el lienzo.
String describirEjercicio(EmpresaElegida empresa) => switch (empresa) {
  EmpresaElegida(
    ejercicioActual: final int anio,
    estadoPresupuesto: 'BORRADOR',
  ) =>
    'presupuesto $anio en BORRADOR',
  EmpresaElegida(ejercicioActual: final int anio, mesAbierto: final int mes) =>
    '${nombrarMes(mes, anio)} ABIERTO',
  EmpresaElegida(ejercicioActual: final int anio) =>
    '$anio con los 12 meses cerrados',
  _ => 'sin presupuesto todavía',
};
