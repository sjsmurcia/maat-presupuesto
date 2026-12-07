import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`,
/// con datos ficticios y las rutas de la empresa demo (`empresa_demo.dart`).
/// Es octubre, el mes abierto, con períodos bimestrales como en el lienzo,
/// y Tecnología con sus dos gastos.
const ejemplosTablero = <String, Object?>{
  '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/meses/$mesAbiertoDemo/tablero':
      {
        'mes': mesAbiertoDemo,
        'cerrado': false,
        'periodo': {'mes_desde': 9, 'mes_hasta': mesAbiertoDemo},
        'acumulado': {'mes_desde': 1, 'mes_hasta': mesAbiertoDemo},
        'areas': [_tecnologia],
      },
};

const Map<String, Object?> _tecnologia = {
  'area_id': 'a0000000-0000-0000-0000-000000000003',
  'codigo': 'TI',
  'nombre': 'Tecnología',
  'area_superior_id': null,
  'cuentas': [
    {
      'cuenta': '5101',
      'nombre': 'Sueldos y salarios',
      'naturaleza': 'GASTO',
      'mes': _sueldosDelMes,
      'periodo': _sueldosDelPeriodo,
      'acumulado': _sueldosDelAcumulado,
    },
    {
      'cuenta': '5204',
      'nombre': 'Servicios en la nube',
      'naturaleza': 'GASTO',
      'mes': _nubeDelMes,
      'periodo': _nubeDelPeriodo,
      'acumulado': _nubeDelAcumulado,
    },
  ],
  'totales': [
    {
      'naturaleza': 'GASTO',
      'mes': _gastosDelMes,
      'periodo': _gastosDelPeriodo,
      'acumulado': _gastosDelAcumulado,
    },
  ],
  'avisos': <Object?>[],
  'totales_con_sub_areas': null,
};

const _sueldosDelMes = {
  'presupuesto': '110000.00',
  'real': '98500.00',
  'variacion': '-11500.00',
  'porcentaje': '89.55',
  'lectura': 'SUBEJECUCION',
};

const _sueldosDelPeriodo = {
  'presupuesto': '220000.00',
  'real': '196800.00',
  'variacion': '-23200.00',
  'porcentaje': '89.45',
  'lectura': 'SUBEJECUCION',
};

const _sueldosDelAcumulado = {
  'presupuesto': '1210000.00',
  'real': '1094800.00',
  'variacion': '-115200.00',
  'porcentaje': '90.48',
  'lectura': 'DENTRO',
};

const _nubeDelMes = {
  'presupuesto': '18000.00',
  'real': '22500.00',
  'variacion': '4500.00',
  'porcentaje': '125.00',
  'lectura': 'SOBREGIRO',
};

const _nubeDelPeriodo = {
  'presupuesto': '36000.00',
  'real': '40950.00',
  'variacion': '4950.00',
  'porcentaje': '113.75',
  'lectura': 'SOBREGIRO',
};

const _nubeDelAcumulado = {
  'presupuesto': '180000.00',
  'real': '176400.00',
  'variacion': '-3600.00',
  'porcentaje': '98.00',
  'lectura': 'DENTRO',
};

const _gastosDelMes = {
  'presupuesto': '128000.00',
  'real': '121000.00',
  'variacion': '-7000.00',
  'porcentaje': '94.53',
  'lectura': 'DENTRO',
};

const _gastosDelPeriodo = {
  'presupuesto': '256000.00',
  'real': '237750.00',
  'variacion': '-18250.00',
  'porcentaje': '92.87',
  'lectura': 'DENTRO',
};

const _gastosDelAcumulado = {
  'presupuesto': '1390000.00',
  'real': '1271200.00',
  'variacion': '-118800.00',
  'porcentaje': '91.45',
  'lectura': 'DENTRO',
};
