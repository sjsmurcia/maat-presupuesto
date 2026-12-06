import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas del tablero que arman los tests, con la forma del
/// contrato de la API (#88).
typedef Json = Map<String, Object?>;

String rutaDelMes(int mes) =>
    '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/meses/$mes/tablero';

Json area(String id, String nombre, {List<Json> cuentas = const []}) => {
  'area_id': id,
  'codigo': id.toUpperCase(),
  'nombre': nombre,
  'area_superior_id': null,
  'cuentas': cuentas,
  'totales': <Json>[],
};

Json tablero(int mes, List<Json> areas, {bool cerrado = false}) => {
  'mes': mes,
  'cerrado': cerrado,
  'periodo': {'mes_desde': mes, 'mes_hasta': mes},
  'acumulado': {'mes_desde': 1, 'mes_hasta': mes},
  'areas': areas,
};
