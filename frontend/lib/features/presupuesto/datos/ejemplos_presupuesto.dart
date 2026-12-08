import 'package:maat_presupuesto/core/http/empresa_demo.dart';

const _ejercicio = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo';

// Las áreas de la semilla (`scripts/semilla_demo.py`), con sus mismos ids.
const _adm = 'a0000000-0000-0000-0000-000000000001';
const _ti = 'a0000000-0000-0000-0000-000000000003';
const _con = 'a0000000-0000-0000-0000-000000000004';
const _vta = 'a0000000-0000-0000-0000-000000000005';

/// Los meses de una fila, sus trimestres y su total, como los suma la API.
typedef _Bloque = Map<String, Object?>;

_Bloque _parejo(String mes, String trimestre, String anio) => {
  'montos': List.filled(12, mes),
  'por_periodo': List.filled(4, trimestre),
  'total': anio,
};

/// El doble en junio y en diciembre, por los décimos (D56); por eso el
/// segundo y el cuarto trimestre suman más.
_Bloque _conDecimos(
  String mes,
  String doble,
  (String, String) trimestres,
  String anio,
) => {
  'montos': [for (var m = 1; m <= 12; m++) m == 6 || m == 12 ? doble : mes],
  'por_periodo': [trimestres.$1, trimestres.$2, trimestres.$1, trimestres.$2],
  'total': anio,
};

final _Bloque _ventas = _parejo('450000.00', '1350000.00', '5400000.00');
final _Bloque _energia = _parejo('38000.00', '114000.00', '456000.00');
final _Bloque _vigilancia = _parejo('28000.00', '84000.00', '336000.00');
final _Bloque _alquiler = _parejo('85000.00', '255000.00', '1020000.00');
final _Bloque _nube = _parejo('45000.00', '135000.00', '540000.00');
final _Bloque _costo = _parejo('270000.00', '810000.00', '3240000.00');
final _Bloque _sueldosDeTecnologia = _conDecimos('110000.00', '220000.00', (
  '330000.00',
  '440000.00',
), '1540000.00');

typedef _Linea = (
  String id,
  String cuenta,
  String descripcion,
  String areaId,
  String? generico,
  _Bloque original,
);

/// Las líneas de `scripts/ejercicio_demo.py`, en el orden de la API: por
/// cuenta y descripción. Las compartidas dicen su genérico (D29).
final List<_Linea> _deLaSemilla = [
  ('lin-1', '4101', 'Ventas de contado', _vta, null, _ventas),
  (
    'lin-2',
    '5101',
    'Sueldos y salarios',
    _adm,
    null,
    _conDecimos('185000.00', '370000.00', (
      '555000.00',
      '740000.00',
    ), '2590000.00'),
  ),
  (
    'lin-3',
    '5101',
    'Sueldos y salarios',
    _con,
    null,
    _conDecimos('96000.00', '192000.00', (
      '288000.00',
      '384000.00',
    ), '1344000.00'),
  ),
  (
    'lin-4',
    '5101',
    'Sueldos y salarios',
    _ti,
    null,
    _sueldosDeTecnologia,
  ),
  (
    'lin-5',
    '5201',
    'Energía eléctrica del edificio',
    _adm,
    'CC-1910',
    _energia,
  ),
  ('lin-6', '5202', 'Vigilancia del edificio', _adm, 'CC-1910', _vigilancia),
  ('lin-7', '5203', 'Alquiler de las oficinas', _adm, 'CC-1910', _alquiler),
  ('lin-8', '5204', 'Nube y correo compartidos', _ti, 'CC-1920', _nube),
  ('lin-9', '6101', 'Costo de la mercadería vendida', _vta, null, _costo),
];

/// El mismo bloque con otro diciembre, que es lo que cambia el traslado.
_Bloque _conDiciembre(
  _Bloque original,
  String diciembre,
  String cuartoTrimestre,
  String anio,
) => {
  'montos': [...(original['montos']! as List<Object?>).take(11), diciembre],
  'por_periodo': [
    ...(original['por_periodo']! as List<Object?>).take(3),
    cuartoTrimestre,
  ],
  'total': anio,
};

const _motivoDelTraslado = 'Una plaza temporal de TI se cubre con la nube';

Map<String, Object?> _movimientoDelTraslado(String monto) => {
  'ajuste_id': 'aj-1',
  'tipo': 'TRASLADO',
  'motivo': _motivoDelTraslado,
  'mes': 12,
  'monto': monto,
};

/// La semilla no registra ajustes. Este traslado aprobado de diciembre, de
/// los sueldos de Tecnología a la nube, deja ver el vigente (D118).
final Map<String, ({Map<String, Object?> movimiento, _Bloque vigente})>
_ajustadas = {
  'lin-4': (
    movimiento: _movimientoDelTraslado('-10000.00'),
    vigente: _conDiciembre(
      _sueldosDeTecnologia,
      '210000.00',
      '430000.00',
      '1530000.00',
    ),
  ),
  'lin-8': (
    movimiento: _movimientoDelTraslado('10000.00'),
    vigente: _conDiciembre(_nube, '55000.00', '145000.00', '550000.00'),
  ),
};

Map<String, Object?> _aJson(_Linea linea) {
  final (id, cuenta, descripcion, areaId, generico, original) = linea;
  return {
    'id': id,
    'cuenta': cuenta,
    'descripcion': descripcion,
    'area_id': areaId,
    'generico': generico,
    'montos': original['montos'],
    'total': original['total'],
  };
}

/// Las respuestas de ejemplo del presupuesto para `MP_CLIENTE=falso`: el
/// ejercicio de la semilla de la demo, con sus cuentas, áreas y genéricos.
final ejemplosPresupuesto = <String, Object?>{
  '$_ejercicio/lineas': [for (final linea in _deLaSemilla) _aJson(linea)],
  '$_ejercicio/presupuesto': _vista,
  '$_ejercicio/ajustes': _ajustes,
  '/empresas/$idEmpresaDemo/areas': areasDemo,
  '/empresas/$idEmpresaDemo/ejercicios': _ejercicioEn('BORRADOR'),
  '$_ejercicio/aprobar': _ejercicioEn('APROBADO'),
  '$_ejercicio/periodos': _vista['periodos'],
  // Mover los meses y borrar, para la demo con el ejercicio en borrador.
  for (final linea in _deLaSemilla) ...{
    '$_ejercicio/lineas/${linea.$1}': null,
    '$_ejercicio/lineas/${linea.$1}/montos': _aJson(linea),
  },
};

/// Lo que responden crear el ejercicio y aprobarlo, recién hechos y sin
/// meses cerrados.
Map<String, Object?> _ejercicioEn(String estado) => {
  'id': 'e0000000-0000-0000-0000-000000002026',
  'anio': anioDemo,
  'estado': estado,
  'ultimo_mes_cerrado': 0,
};

/// Aprobado y con octubre abierto, como la demo: cerrar un mes pide el
/// presupuesto aprobado (D95). Sin ajustes, el vigente es el original
/// (D118), y sin ejercicio 2025 en la semilla, el anterior llega en null.
/// Los subtotales y el total son del original, como los suma la API.
final _vista = <String, Object?>{
  'ejercicio': {
    'anio': anioDemo,
    'estado': 'APROBADO',
    'ultimo_mes_cerrado': mesAbiertoDemo - 1,
  },
  'periodos': [
    for (final (desde, hasta) in [(1, 3), (4, 6), (7, 9), (10, 12)])
      {'mes_desde': desde, 'mes_hasta': hasta},
  ],
  'lineas': [
    for (final linea in _deLaSemilla)
      {
        ..._aJson(linea),
        'por_periodo': linea.$6['por_periodo'],
        'anterior': null,
        'ajustes': [?_ajustadas[linea.$1]?.movimiento],
        'vigente': _ajustadas[linea.$1]?.vigente ?? linea.$6,
      },
  ],
  'cuentas': [
    for (final (cuenta, bloque) in [
      ('4101', _ventas),
      (
        '5101',
        _conDecimos('391000.00', '782000.00', (
          '1173000.00',
          '1564000.00',
        ), '5474000.00'),
      ),
      ('5201', _energia),
      ('5202', _vigilancia),
      ('5203', _alquiler),
      ('5204', _nube),
      ('6101', _costo),
    ])
      {'cuenta': cuenta, ...bloque, 'anterior': null},
  ],
  'total': _conDecimos(
    '1307000.00',
    '1698000.00',
    ('3921000.00', '4312000.00'),
    '16466000.00',
  ),
  'cifras': {
    'total': '16466000.00',
    'compartido': '2352000.00',
    'lineas': 9,
    'cuentas': 7,
    'responsables': 4,
  },
};

const _analista = 'analista@ejemplo.edu';
const _segundoAnalista = 'segundo.analista@ejemplo.edu';

Map<String, Object?> _movimiento(String lineaId, int mes, String monto) => {
  'linea_id': lineaId,
  'mes': mes,
  'monto': monto,
  'linea_nueva': null,
};

/// Uno de cada estado, como los manda `GET …/ajustes`: el traslado aprobado
/// por el segundo analista (cuatro ojos, D116), una rebaja que rechazó con
/// su motivo y un aumento que espera su aprobación.
final List<Map<String, Object?>> _ajustes = [
  {
    'id': 'aj-1',
    'tipo': 'TRASLADO',
    'estado': 'APROBADO',
    'motivo': _motivoDelTraslado,
    'anula_id': null,
    'registrado_por': _analista,
    'registrado_en': '2026-10-05T15:30:00+00:00',
    'aprobado_por': _segundoAnalista,
    'aprobado_en': '2026-10-06T14:10:00+00:00',
    'rechazado_por': null,
    'rechazado_en': null,
    'motivo_del_rechazo': null,
    'movimientos': [
      _movimiento('lin-4', 12, '-10000.00'),
      _movimiento('lin-8', 12, '10000.00'),
    ],
  },
  {
    'id': 'aj-2',
    'tipo': 'REBAJA',
    'estado': 'RECHAZADO',
    'motivo': 'Se renegocia el contrato de vigilancia',
    'anula_id': null,
    'registrado_por': _analista,
    'registrado_en': '2026-10-08T15:00:00+00:00',
    'aprobado_por': null,
    'aprobado_en': null,
    'rechazado_por': _segundoAnalista,
    'rechazado_en': '2026-10-09T17:45:00+00:00',
    'motivo_del_rechazo': 'El contrato nuevo todavía no está firmado',
    'movimientos': [_movimiento('lin-6', 11, '-2000.00')],
  },
  {
    'id': 'aj-3',
    'tipo': 'AUMENTO',
    'estado': 'PENDIENTE',
    'motivo': 'La tarifa de energía sube desde octubre',
    'anula_id': null,
    'registrado_por': _analista,
    'registrado_en': '2026-10-12T16:00:00+00:00',
    'aprobado_por': null,
    'aprobado_en': null,
    'rechazado_por': null,
    'rechazado_en': null,
    'motivo_del_rechazo': null,
    'movimientos': [_movimiento('lin-5', 10, '4000.00')],
  },
];
