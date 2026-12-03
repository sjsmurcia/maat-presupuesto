/// El id ficticio de la empresa demo en `MP_CLIENTE=falso`. Tiene que ser el
/// mismo que trae el ejemplo de `GET /empresas`.
const idEmpresaDemo = 'emp-demo';

List<String> _doceVeces(String monto) => List.filled(12, monto);

/// Las respuestas de ejemplo del presupuesto para `MP_CLIENTE=falso`, con
/// datos ficticios: un gasto directo de cada área y uno compartido (D29).
final ejemplosPresupuesto = <String, Object?>{
  '/empresas/$idEmpresaDemo/ejercicios/2026/lineas': [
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
