import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas del tablero que arman los tests, con la forma del
/// contrato de la API (#88).
typedef Json = Map<String, Object?>;

String rutaDelMes(int mes) =>
    '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/meses/$mes/tablero';

Json area(
  String id,
  String nombre, {
  List<Json> cuentas = const [],
  List<Json> avisos = const [],
  List<Json>? conSubAreas,
}) => {
  'area_id': id,
  'codigo': id.toUpperCase(),
  'nombre': nombre,
  'area_superior_id': null,
  'cuentas': cuentas,
  'totales': <Json>[],
  'avisos': avisos,
  'totales_con_sub_areas': conSubAreas,
};

/// Lo que se quedó en un genérico, con montos distintos en cada rango.
Json aviso(String generico, String cuenta, String motivo) => {
  'generico': generico,
  'cuenta': cuenta,
  'motivo': motivo,
  'mes': {'presupuesto': '400.00', 'real': '500.00'},
  'periodo': {'presupuesto': '800.00', 'real': '1000.00'},
  'acumulado': {'presupuesto': '2000.00', 'real': '2650.00'},
};

Json tablero(int mes, List<Json> areas, {bool cerrado = false}) => {
  'mes': mes,
  'cerrado': cerrado,
  'periodo': {'mes_desde': mes, 'mes_hasta': mes},
  'acumulado': {'mes_desde': 1, 'mes_hasta': mes},
  'areas': areas,
};
