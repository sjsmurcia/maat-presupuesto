import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/ejecucion/celda.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Lo que mide el reporte: el mes elegido y lo de enero a ese mes (D105).
/// Su nombre es la llave del JSON.
enum RangoDelReporte { mes, acumulado }

/// Un área que el usuario puede elegir; con su superior se arma el árbol
/// (D109).
class AreaDelReporte {
  const AreaDelReporte({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.areaSuperiorId,
  });

  factory AreaDelReporte.desdeJson(Map<String, Object?> json) => AreaDelReporte(
    id: json['area_id']! as String,
    codigo: json['codigo']! as String,
    nombre: json['nombre']! as String,
    areaSuperiorId: json['area_superior_id'] as String?,
  );

  final String id;
  final String codigo;
  final String nombre;
  final String? areaSuperiorId;
}

/// Lo presupuestado y lo real de un mes de la serie.
typedef MesDeLaSerie = ({int mes, Decimal presupuesto, Decimal real});

/// Una de las cuentas que más se apartaron en el mes, con su celda (D136).
typedef VariacionDelMes = ({String cuenta, String nombre, Celda celda});

/// Una cuenta con su celda del mes y la del acumulado.
class CuentaDelReporte {
  const CuentaDelReporte({
    required this.cuenta,
    required this.nombre,
    required this.celdas,
  });

  factory CuentaDelReporte.desdeJson(Map<String, Object?> json) =>
      CuentaDelReporte(
        cuenta: json['cuenta']! as String,
        nombre: json['nombre']! as String,
        celdas: _celdasDesdeJson(json),
      );

  final String cuenta;
  final String nombre;
  final Map<RangoDelReporte, Celda> celdas;
}

/// Lo de una naturaleza, que nunca se suma con otra (D107).
class NaturalezaDelReporte {
  const NaturalezaDelReporte({
    required this.naturaleza,
    required this.total,
    required this.serie,
    required this.mayoresVariaciones,
    required this.cuentas,
  });

  factory NaturalezaDelReporte.desdeJson(Map<String, Object?> json) =>
      NaturalezaDelReporte(
        naturaleza: json['naturaleza']! as String,
        total: _celdasDesdeJson(json['total']! as Map<String, Object?>),
        serie: [
          for (final mes in json['serie']! as List<Object?>)
            _mesDesdeJson(mes! as Map<String, Object?>),
        ],
        mayoresVariaciones: [
          for (final cuenta in json['mayores_variaciones']! as List<Object?>)
            _variacionDesdeJson(cuenta! as Map<String, Object?>),
        ],
        cuentas: [
          for (final cuenta in json['cuentas']! as List<Object?>)
            CuentaDelReporte.desdeJson(cuenta! as Map<String, Object?>),
        ],
      );

  final String naturaleza;
  final Map<RangoDelReporte, Celda> total;
  final List<MesDeLaSerie> serie;

  /// De la mayor a la menor; la API ya las eligió.
  final List<VariacionDelMes> mayoresVariaciones;
  final List<CuentaDelReporte> cuentas;
}

/// La ejecución de un área con sus sub-áreas, de enero al mes elegido
/// (D136). `areaId` es null cuando el usuario no tiene nada que comparar.
class EjecucionPorArea {
  const EjecucionPorArea({
    required this.mes,
    required this.estaCerrado,
    required this.areas,
    required this.areaId,
    required this.naturalezas,
  });

  factory EjecucionPorArea.desdeJson(Map<String, Object?> json) =>
      EjecucionPorArea(
        mes: json['mes']! as int,
        estaCerrado: json['cerrado']! as bool,
        areas: [
          for (final area in json['areas']! as List<Object?>)
            AreaDelReporte.desdeJson(area! as Map<String, Object?>),
        ],
        areaId: json['area_id'] as String?,
        naturalezas: [
          for (final bloque in json['naturalezas']! as List<Object?>)
            NaturalezaDelReporte.desdeJson(bloque! as Map<String, Object?>),
        ],
      );

  final int mes;
  final bool estaCerrado;
  final List<AreaDelReporte> areas;
  final String? areaId;
  final List<NaturalezaDelReporte> naturalezas;
}

Map<RangoDelReporte, Celda> _celdasDesdeJson(Map<String, Object?> json) => {
  for (final rango in RangoDelReporte.values)
    rango: Celda.desdeJson(json[rango.name]! as Map<String, Object?>),
};

MesDeLaSerie _mesDesdeJson(Map<String, Object?> json) => (
  mes: json['mes']! as int,
  presupuesto: montoDesdeJson(json['presupuesto']),
  real: montoDesdeJson(json['real']),
);

VariacionDelMes _variacionDesdeJson(Map<String, Object?> json) => (
  cuenta: json['cuenta']! as String,
  nombre: json['nombre']! as String,
  celda: Celda.desdeJson(json),
);
