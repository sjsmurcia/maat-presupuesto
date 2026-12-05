import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _ejercicio = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo';

List<String> _doceVeces(String monto) => List.filled(12, monto);

List<String> _tresVeces(String monto) => List.filled(3, monto);

/// Las respuestas de ejemplo del presupuesto para `MP_CLIENTE=falso`, con
/// datos ficticios: un gasto directo de cada área y uno compartido (D29).
final ejemplosPresupuesto = <String, Object?>{
  '$_ejercicio/lineas': _lineas,
  '$_ejercicio/presupuesto': _vista,
};

final List<Map<String, Object?>> _lineas = [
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
];

/// Lo de cada línea por cuatrimestre y lo aprobado el año anterior (D36): la
/// de licencias es nueva, y su cuenta trae lo de una línea que ya no está.
const _porPeriodo = ['400000.00', '20000.00', '80000.00'];
const List<String?> _anteriorDeLaLinea = ['1150000.00', null, '228000.00'];
const _anteriorDeLaCuenta = ['1150000.00', '54000.00', '228000.00'];

/// La vista está aprobada: la demo ya cerró los meses antes del abierto, y
/// eso pide el presupuesto aprobado (D95).
final _vista = <String, Object?>{
  'ejercicio': {
    'anio': anioDemo,
    'estado': 'APROBADO',
    'ultimo_mes_cerrado': mesAbiertoDemo - 1,
  },
  'periodos': [
    for (final (desde, hasta) in [(1, 4), (5, 8), (9, 12)])
      {'mes_desde': desde, 'mes_hasta': hasta},
  ],
  'lineas': [
    for (final (i, linea) in _lineas.indexed)
      {
        ...linea,
        'por_periodo': _tresVeces(_porPeriodo[i]),
        'anterior': _anteriorDeLaLinea[i],
      },
  ],
  'cuentas': [
    for (final (i, linea) in _lineas.indexed)
      {
        'cuenta': linea['cuenta'],
        'montos': linea['montos'],
        'por_periodo': _tresVeces(_porPeriodo[i]),
        'total': linea['total'],
        'anterior': _anteriorDeLaCuenta[i],
      },
  ],
  'total': {
    'montos': _doceVeces('125000.00'),
    'por_periodo': _tresVeces('500000.00'),
    'total': '1500000.00',
  },
  'cifras': {
    'total': '1500000.00',
    'compartido': '240000.00',
    'lineas': 3,
    'cuentas': 3,
    'responsables': 3,
  },
};
