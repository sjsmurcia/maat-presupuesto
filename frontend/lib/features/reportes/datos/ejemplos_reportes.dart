import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo de los reportes para `MP_CLIENTE=falso`, con
/// datos ficticios: Tecnología en octubre, el mes abierto, con sus dos
/// gastos y la serie de enero a octubre.
final Map<String, Object?> ejemplosReportes = {
  _ruta: _tecnologia,
  '$_ruta?area_id=$_idTecnologia': _tecnologia,
};

const _ruta =
    '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/meses/$mesAbiertoDemo'
    '/reportes/ejecucion-por-area';

const _idTecnologia = 'a0000000-0000-0000-0000-000000000003';

/// Lo real de cada mes; lo presupuestado es 128,000.00 todos los meses.
const _realPorMes = [
  '118500.00', '121300.00', '125900.00', '119800.00', '131200.00', //
  '127400.00', '124600.00', '133900.00', '126300.00', '121000.00', //
];

final Map<String, Object?> _tecnologia = {
  'mes': mesAbiertoDemo,
  'cerrado': false,
  'areas': [
    {
      'area_id': _idTecnologia,
      'codigo': 'TI',
      'nombre': 'Tecnología',
      'area_superior_id': null,
    },
  ],
  'area_id': _idTecnologia,
  'naturalezas': [
    {
      'naturaleza': 'GASTO',
      'total': {'mes': _totalDelMes, 'acumulado': _totalDelAcumulado},
      'serie': [
        for (final (indice, real) in _realPorMes.indexed)
          {'mes': indice + 1, 'presupuesto': '128000.00', 'real': real},
      ],
      'mayores_variaciones': [
        {..._sueldos, ..._sueldosDelMes},
        {..._nube, ..._nubeDelMes},
      ],
      'cuentas': [
        {..._sueldos, 'mes': _sueldosDelMes, 'acumulado': _sueldosDelAcumulado},
        {..._nube, 'mes': _nubeDelMes, 'acumulado': _nubeDelAcumulado},
      ],
    },
  ],
};

const _sueldos = {'cuenta': '5101', 'nombre': 'Sueldos y salarios'};
const _nube = {'cuenta': '5204', 'nombre': 'Servicios en la nube'};

final Map<String, Object?> _totalDelMes = _celda(
  '128000.00',
  '121000.00',
  '-7000.00',
  '94.53',
  'DENTRO',
);
final Map<String, Object?> _totalDelAcumulado = _celda(
  '1280000.00',
  '1249900.00',
  '-30100.00',
  '97.65',
  'DENTRO',
);
final Map<String, Object?> _sueldosDelMes = _celda(
  '110000.00',
  '98500.00',
  '-11500.00',
  '89.55',
  'SUBEJECUCION',
);
final Map<String, Object?> _sueldosDelAcumulado = _celda(
  '1100000.00',
  '1073500.00',
  '-26500.00',
  '97.59',
  'DENTRO',
);
final Map<String, Object?> _nubeDelMes = _celda(
  '18000.00',
  '22500.00',
  '4500.00',
  '125.00',
  'SOBREGIRO',
);
final Map<String, Object?> _nubeDelAcumulado = _celda(
  '180000.00',
  '176400.00',
  '-3600.00',
  '98.00',
  'DENTRO',
);

Map<String, Object?> _celda(
  String presupuesto,
  String real,
  String variacion,
  String porcentaje,
  String lectura,
) => {
  'presupuesto': presupuesto,
  'real': real,
  'variacion': variacion,
  'porcentaje': porcentaje,
  'lectura': lectura,
};
