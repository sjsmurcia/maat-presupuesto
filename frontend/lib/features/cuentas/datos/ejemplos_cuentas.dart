import 'package:maat_presupuesto/core/http/empresa_demo.dart';

/// Las respuestas de ejemplo de esta funcionalidad para `MP_CLIENTE=falso`,
/// con el catálogo de la semilla de la demo (`scripts/semilla_demo.py`).
final ejemplosCuentas = <String, Object?>{
  '/empresas/$idEmpresaDemo/cuentas': [
    _grupo('1', 'Activo', 'ACTIVO'),
    _detalle('1101', 'Bancos', grupo: '1', naturaleza: 'ACTIVO'),
    _grupo('2', 'Pasivo', 'PASIVO'),
    _detalle('2101', 'Proveedores', grupo: '2', naturaleza: 'PASIVO'),
    _grupo('4', 'Ingresos', 'INGRESO'),
    _detalle(
      '4101',
      'Ventas de contado',
      grupo: '4',
      naturaleza: 'INGRESO',
      recibePresupuesto: true,
    ),
    _grupo('5', 'Gastos', 'GASTO'),
    for (final (codigo, nombre) in _gastosQueSeReparten)
      _detalle(
        codigo,
        nombre,
        grupo: '5',
        naturaleza: 'GASTO',
        recibePresupuesto: true,
        seReparte: true,
      ),
    _detalle(
      '5299',
      'Papelería (en desuso)',
      grupo: '5',
      naturaleza: 'GASTO',
      activa: false,
    ),
    _grupo('6', 'Costos', 'COSTO'),
    _detalle(
      '6101',
      'Costo de ventas',
      grupo: '6',
      naturaleza: 'COSTO',
      recibePresupuesto: true,
      seReparte: true,
    ),
  ],
};

const _gastosQueSeReparten = [
  ('5101', 'Sueldos y salarios'),
  ('5201', 'Energía eléctrica'),
  ('5202', 'Vigilancia'),
  ('5203', 'Alquiler'),
  ('5204', 'Servicios en la nube'),
];

/// Una cuenta de primer nivel: solo suma a sus hijas.
Map<String, Object?> _grupo(String codigo, String nombre, String naturaleza) =>
    _cuenta(codigo, nombre, null, naturaleza, esDetalle: false);

/// Una cuenta de detalle con lo que la API dice de ella, que aquí se copia:
/// lo decide el dominio (D34 y D91).
Map<String, Object?> _detalle(
  String codigo,
  String nombre, {
  required String grupo,
  required String naturaleza,
  bool activa = true,
  bool recibePresupuesto = false,
  bool seReparte = false,
}) => _cuenta(
  codigo,
  nombre,
  grupo,
  naturaleza,
  activa: activa,
  recibePresupuesto: recibePresupuesto,
  seReparte: seReparte,
);

Map<String, Object?> _cuenta(
  String codigo,
  String nombre,
  String? superior,
  String naturaleza, {
  bool esDetalle = true,
  bool activa = true,
  bool recibePresupuesto = false,
  bool seReparte = false,
}) => {
  'codigo': codigo,
  'nombre': nombre,
  'codigo_superior': superior,
  'naturaleza': naturaleza,
  'es_detalle': esDetalle,
  'activa': activa,
  'recibe_presupuesto': recibePresupuesto,
  'se_reparte': seReparte,
};
