import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Lo que mide el tablero (D105). Su nombre es la llave del JSON.
enum Rango { mes, periodo, acumulado }

/// Los meses que suma un rango, de `desde` a `hasta`.
typedef MesesDelRango = ({int desde, int hasta});

/// Lo real contra lo presupuestado en un rango. La variación, el porcentaje
/// y la lectura los calcula la API (D100, D101 y D106): aquí solo se leen.
class Celda {
  const Celda({
    required this.presupuesto,
    required this.real,
    required this.variacion,
    required this.porcentaje,
    required this.lectura,
  });

  factory Celda.desdeJson(Map<String, Object?> json) => Celda(
    presupuesto: montoDesdeJson(json['presupuesto']),
    real: montoDesdeJson(json['real']),
    variacion: montoDesdeJson(json['variacion']),
    porcentaje: json['porcentaje'] as String?,
    lectura: json['lectura']! as String,
  );

  final Decimal presupuesto;
  final Decimal real;
  final Decimal variacion;

  /// Como lo manda la API, con 2 decimales; null con presupuesto cero.
  final String? porcentaje;
  final String lectura;
}

/// Una cuenta, o el total de una naturaleza (D107), con una celda por rango.
class FilaDelTablero {
  const FilaDelTablero({
    required this.cuenta,
    required this.nombre,
    required this.naturaleza,
    required this.celdas,
  });

  factory FilaDelTablero.desdeJson(Map<String, Object?> json) => FilaDelTablero(
    cuenta: json['cuenta'] as String?,
    nombre: json['nombre'] as String?,
    naturaleza: json['naturaleza']! as String,
    celdas: {
      for (final rango in Rango.values)
        rango: Celda.desdeJson(json[rango.name]! as Map<String, Object?>),
    },
  );

  /// El código y el nombre de la cuenta; un total no los lleva.
  final String? cuenta;
  final String? nombre;
  final String naturaleza;
  final Map<Rango, Celda> celdas;
}

/// Lo presupuestado y lo real que se quedó en un genérico, en un rango.
typedef MontosDelAviso = ({Decimal presupuesto, Decimal real});

/// Lo que se quedó en un genérico del área, con su motivo. Trae su mes, su
/// período y su acumulado aunque ese mes no haya pasado nada (D110).
class AvisoDelTablero {
  const AvisoDelTablero({
    required this.generico,
    required this.cuenta,
    required this.motivo,
    required this.montos,
  });

  factory AvisoDelTablero.desdeJson(Map<String, Object?> json) =>
      AvisoDelTablero(
        generico: json['generico']! as String,
        cuenta: json['cuenta']! as String,
        motivo: json['motivo']! as String,
        montos: {
          for (final rango in Rango.values)
            rango: _montosDesdeJson(json[rango.name]),
        },
      );

  final String generico;
  final String cuenta;
  final String motivo;
  final Map<Rango, MontosDelAviso> montos;
}

/// Un área con lo propio: sus cuentas, un total por naturaleza y los avisos
/// de sus genéricos. Un área superior trae además su total con todas sus
/// sub-áreas (D109).
class AreaDelTablero {
  const AreaDelTablero({
    required this.id,
    required this.nombre,
    required this.cuentas,
    required this.totales,
    required this.avisos,
    required this.totalesConSubAreas,
  });

  factory AreaDelTablero.desdeJson(Map<String, Object?> json) => AreaDelTablero(
    id: json['area_id']! as String,
    nombre: json['nombre']! as String,
    cuentas: _filasDesdeJson(json['cuentas']),
    totales: _filasDesdeJson(json['totales']),
    avisos: [
      for (final aviso in json['avisos']! as List<Object?>)
        AvisoDelTablero.desdeJson(aviso! as Map<String, Object?>),
    ],
    totalesConSubAreas: switch (json['totales_con_sub_areas']) {
      null => null,
      final totales => _filasDesdeJson(totales),
    },
  );

  final String id;
  final String nombre;
  final List<FilaDelTablero> cuentas;
  final List<FilaDelTablero> totales;
  final List<AvisoDelTablero> avisos;

  /// Lo propio más todo lo de abajo, por naturaleza; null sin sub-áreas.
  final List<FilaDelTablero>? totalesConSubAreas;
}

/// El tablero de un mes, con las áreas que el usuario ve (D52).
class Tablero {
  const Tablero({
    required this.estaCerrado,
    required this.meses,
    required this.areas,
  });

  factory Tablero.desdeJson(Map<String, Object?> json) {
    final mes = json['mes']! as int;
    return Tablero(
      estaCerrado: json['cerrado']! as bool,
      meses: {
        Rango.mes: (desde: mes, hasta: mes),
        Rango.periodo: _mesesDesdeJson(json['periodo']),
        Rango.acumulado: _mesesDesdeJson(json['acumulado']),
      },
      areas: [
        for (final area in json['areas']! as List<Object?>)
          AreaDelTablero.desdeJson(area! as Map<String, Object?>),
      ],
    );
  }

  final bool estaCerrado;
  final Map<Rango, MesesDelRango> meses;
  final List<AreaDelTablero> areas;
}

List<FilaDelTablero> _filasDesdeJson(Object? json) => [
  for (final fila in json! as List<Object?>)
    FilaDelTablero.desdeJson(fila! as Map<String, Object?>),
];

MesesDelRango _mesesDesdeJson(Object? json) {
  final meses = json! as Map<String, Object?>;
  return (desde: meses['mes_desde']! as int, hasta: meses['mes_hasta']! as int);
}

MontosDelAviso _montosDesdeJson(Object? json) {
  final montos = json! as Map<String, Object?>;
  return (
    presupuesto: montoDesdeJson(montos['presupuesto']),
    real: montoDesdeJson(montos['real']),
  );
}
