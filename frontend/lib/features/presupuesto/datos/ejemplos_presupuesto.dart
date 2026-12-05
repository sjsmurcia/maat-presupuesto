import 'package:maat_presupuesto/core/http/empresa_demo.dart';

List<String> _doceVeces(String monto) => List.filled(12, monto);

/// Las respuestas de ejemplo del presupuesto para `MP_CLIENTE=falso`, con
/// datos ficticios: un gasto directo de cada área y uno compartido (D29).
final ejemplosPresupuesto = <String, Object?>{
  '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/lineas': [
    {
      'id': 'lin-1',
      'cuenta': '6101',
      'descripcion': 'Sueldos de vendedores',
      'area_id': 'area-ven',
      'generico': null,
      'montos': _doceVeces('100000.00'),
      'total': '1200000.00',
    },
    {
      'id': 'lin-2',
      'cuenta': '6205',
      'descripcion': 'Licencias de diseño',
      'area_id': 'area-ti',
      'generico': null,
      'montos': _doceVeces('5000.00'),
      'total': '60000.00',
    },
    {
      'id': 'lin-3',
      'cuenta': '6301',
      'descripcion': 'Energía del edificio',
      'area_id': 'area-adm',
      'generico': 'EDIFICIO',
      'montos': _doceVeces('20000.00'),
      'total': '240000.00',
    },
  ],
};
