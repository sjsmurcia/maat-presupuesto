import 'package:decimal/decimal.dart';

/// Una base de reparto (D44) con sus versiones del ejercicio: las vigentes
/// y las reemplazadas, que quedan para consultar (D79).
class BaseDeReparto {
  const BaseDeReparto({
    required this.id,
    required this.nombre,
    required this.versiones,
  });

  factory BaseDeReparto.desdeJson(Map<String, Object?> json) => BaseDeReparto(
    id: json['id']! as String,
    nombre: json['nombre']! as String,
    versiones: [
      for (final version in json['versiones']! as List<Object?>)
        VersionDeBase.desdeJson(version! as Map<String, Object?>),
    ],
  );

  final String id;
  final String nombre;

  /// Por mes y, en el mismo mes, la más nueva primero, como las manda la API.
  final List<VersionDeBase> versiones;
}

/// Una versión vale desde su mes hasta la siguiente (D84).
class VersionDeBase {
  const VersionDeBase({
    required this.mesDesde,
    required this.creadaPor,
    required this.creadaEn,
    required this.reemplazadaEn,
    required this.valores,
  });

  factory VersionDeBase.desdeJson(Map<String, Object?> json) => VersionDeBase(
    mesDesde: json['mes_desde']! as int,
    creadaPor: json['creada_por'] as String?,
    creadaEn: DateTime.parse(json['creada_en']! as String),
    reemplazadaEn: switch (json['reemplazada_en']) {
      final String fecha => DateTime.parse(fecha),
      _ => null,
    },
    valores: [
      for (final valor in json['valores']! as List<Object?>)
        ValorDeBase.desdeJson(valor! as Map<String, Object?>),
    ],
  );

  final int mesDesde;
  final String? creadaPor;
  final DateTime creadaEn;
  final DateTime? reemplazadaEn;
  final List<ValorDeBase> valores;

  bool get esVigente => reemplazadaEn == null;
}

/// El número de un destino. No es dinero: lleva los decimales que traiga.
class ValorDeBase {
  const ValorDeBase({required this.destino, required this.valor});

  factory ValorDeBase.desdeJson(Map<String, Object?> json) => ValorDeBase(
    destino: json['destino']! as String,
    valor: Decimal.parse(json['valor']! as String),
  );

  final String destino;
  final Decimal valor;
}
