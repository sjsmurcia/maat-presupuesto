import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/features/reglas/datos/leer_lista.dart';

/// Una versión de la regla de un genérico y una cuenta, como la manda
/// `GET …/reglas` (D42 y D79). No se edita: la reemplaza otra del mismo mes.
class VersionDeRegla {
  const VersionDeRegla({
    required this.id,
    required this.generico,
    required this.cuenta,
    required this.mesDesde,
    required this.creadaPor,
    required this.creadaEn,
    required this.reemplazadaEn,
    required this.fijos,
    required this.pedazos,
  });

  factory VersionDeRegla.desdeJson(Map<String, Object?> json) {
    final reemplazada = json['reemplazada_en'] as String?;
    return VersionDeRegla(
      id: json['id']! as String,
      generico: json['generico']! as String,
      cuenta: json['cuenta']! as String,
      mesDesde: json['mes_desde']! as int,
      creadaPor: json['creada_por'] as String?,
      creadaEn: DateTime.parse(json['creada_en']! as String),
      reemplazadaEn: reemplazada == null ? null : DateTime.parse(reemplazada),
      fijos: leerLista(json['fijos'], MontoFijo.desdeJson),
      pedazos: leerLista(json['pedazos'], Pedazo.desdeJson),
    );
  }

  final String id;
  final String generico;
  final String cuenta;
  final int mesDesde;
  final String? creadaPor;
  final DateTime creadaEn;
  final DateTime? reemplazadaEn;
  final List<MontoFijo> fijos;
  final List<Pedazo> pedazos;

  bool get estaReemplazada => reemplazadaEn != null;
}

/// El monto fijo de un centro, el mismo cada mes que vale la versión (D78).
class MontoFijo {
  const MontoFijo({required this.centro, required this.monto});

  factory MontoFijo.desdeJson(Map<String, Object?> json) => MontoFijo(
    centro: json['centro']! as String,
    monto: montoDesdeJson(json['monto']),
  );

  final String centro;
  final Decimal monto;
}

/// Un pedazo de lo que queda después de los fijos (D43): va entero a un
/// centro, o se reparte por una base, toda o solo algunos destinos (D80).
class Pedazo {
  const Pedazo({
    required this.porcentaje,
    this.centro,
    this.baseId,
    this.todaLaBase = false,
    this.destinos = const [],
  });

  factory Pedazo.desdeJson(Map<String, Object?> json) => Pedazo(
    porcentaje: json['porcentaje']! as String,
    centro: json['centro'] as String?,
    baseId: json['base_id'] as String?,
    todaLaBase: json['toda_la_base'] as bool? ?? false,
    destinos: [
      for (final destino in json['destinos'] as List? ?? []) '$destino',
    ],
  );

  /// Como llega, con los decimales que tenga: un porcentaje no es dinero.
  final String porcentaje;
  final String? centro;
  final String? baseId;
  final bool todaLaBase;
  final List<String> destinos;
}
