import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

/// Lo que le tocó de una cuenta a un centro, o a un área sin centro, con
/// lo presupuestado y lo real repartidos por la misma regla (D97 y D99).
class FilaDeLaFoto {
  const FilaDeLaFoto({
    required this.cuenta,
    required this.areaId,
    required this.centro,
    required this.origen,
    required this.destino,
    required this.motivo,
    required this.presupuesto,
    required this.real,
  });

  factory FilaDeLaFoto.desdeJson(Map<String, Object?> json) => FilaDeLaFoto(
    cuenta: json['cuenta']! as String,
    areaId: json['area_id']! as String,
    centro: json['centro'] as String?,
    origen: json['origen'] as String?,
    destino: json['destino']! as String,
    motivo: json['motivo'] as String?,
    presupuesto: montoDesdeJson(json['presupuesto']),
    real: montoDesdeJson(json['real']),
  );

  final String cuenta;
  final String areaId;

  /// Null en el presupuesto directo de un área, que no lleva centro (D97).
  final String? centro;

  /// Donde cayó el monto: el mismo centro o el genérico que lo repartió.
  final String? origen;

  /// `DIRECTO`, `DISTRIBUIDO` o `CENTRALIZADO`, como lo clasifica la API.
  final String destino;

  /// Por qué se quedó en el genérico; null si no se quedó.
  final String? motivo;
  final Decimal presupuesto;
  final Decimal real;
}

/// Un monto que se quedó en su genérico, con el motivo (D12, D45 y D82).
class AvisoDelCierre {
  const AvisoDelCierre({
    required this.generico,
    required this.cuenta,
    required this.motivo,
    required this.presupuesto,
    required this.real,
  });

  factory AvisoDelCierre.desdeJson(Map<String, Object?> json) => AvisoDelCierre(
    generico: json['generico']! as String,
    cuenta: json['cuenta']! as String,
    motivo: json['motivo']! as String,
    presupuesto: montoDesdeJson(json['presupuesto']),
    real: montoDesdeJson(json['real']),
  );

  final String generico;
  final String cuenta;
  final String motivo;
  final Decimal presupuesto;
  final Decimal real;
}

/// La foto de un mes: la guardada si está cerrado (D21) o la que se
/// calcula del abierto sin guardar nada. Los totales los suma la API.
class FotoDelCierre {
  const FotoDelCierre({
    required this.mes,
    required this.estaCerrado,
    required this.filas,
    required this.avisos,
    required this.totalPresupuesto,
    required this.totalReal,
  });

  factory FotoDelCierre.desdeJson(Map<String, Object?> json) {
    final totales = json['totales']! as Map<String, Object?>;
    return FotoDelCierre(
      mes: json['mes']! as int,
      estaCerrado: json['cerrado']! as bool,
      filas: [
        for (final fila in _lista(json['filas'])) FilaDeLaFoto.desdeJson(fila),
      ],
      avisos: [
        for (final aviso in _lista(json['avisos']))
          AvisoDelCierre.desdeJson(aviso),
      ],
      totalPresupuesto: montoDesdeJson(totales['presupuesto']),
      totalReal: montoDesdeJson(totales['real']),
    );
  }

  final int mes;
  final bool estaCerrado;
  final List<FilaDeLaFoto> filas;
  final List<AvisoDelCierre> avisos;
  final Decimal totalPresupuesto;
  final Decimal totalReal;
}

List<Map<String, Object?>> _lista(Object? json) =>
    (json! as List<Object?>).cast();
