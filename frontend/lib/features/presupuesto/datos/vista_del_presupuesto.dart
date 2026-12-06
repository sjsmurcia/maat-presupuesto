import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/linea_de_detalle.dart';

typedef _Json = Map<String, Object?>;

List<Decimal> _montosDe(Object? lista) =>
    (lista! as List<Object?>).map(montoDesdeJson).toList();

Decimal? _montoONull(Object? valor) =>
    valor == null ? null : montoDesdeJson(valor);

/// Los 12 meses de una fila con sus subtotales por período y su total, tal
/// como los suma la API.
class Montos {
  const Montos({
    required this.meses,
    required this.porPeriodo,
    required this.total,
  });

  factory Montos.desdeJson(Map<String, Object?> json) => Montos(
    meses: _montosDe(json['montos']),
    porPeriodo: _montosDe(json['por_periodo']),
    total: montoDesdeJson(json['total']),
  );

  final List<Decimal> meses;
  final List<Decimal> porPeriodo;
  final Decimal total;
}

/// Un rango de meses, los dos incluidos: (1, 4) es de enero a abril (D57).
typedef Periodo = ({int desde, int hasta});

/// Una fila de la rejilla: la línea de detalle o el subtotal de su cuenta,
/// con lo aprobado el año anterior (D36). `anterior` es null si no hay.
typedef FilaDeLaVista = ({Montos montos, Decimal? anterior});

/// Un movimiento aprobado de la línea, con el tipo y el motivo de su ajuste.
/// Un traslado entre dos meses de la misma línea trae dos (D117).
typedef AjusteDeLaLinea = ({
  String ajusteId,
  String tipo,
  String motivo,
  int mes,
  Decimal monto,
});

/// Una línea de detalle con su original, sus ajustes aprobados y su vigente,
/// que es el original más esos ajustes y lo calcula la API (D118).
typedef LineaDeLaVista = ({
  LineaDeDetalle linea,
  FilaDeLaVista fila,
  List<AjusteDeLaLinea> ajustes,
  Montos vigente,
});

/// Las cifras de la tira de arriba, sobre las líneas que el usuario ve.
typedef Cifras = ({
  Decimal total,
  Decimal compartido,
  int lineas,
  int cuentas,
  int responsables,
});

/// La pantalla del presupuesto en una respuesta (`GET …/presupuesto`).
class VistaDelPresupuesto {
  const VistaDelPresupuesto({
    required this.anio,
    required this.estado,
    required this.periodos,
    required this.lineas,
    required this.cuentas,
    required this.total,
    required this.cifras,
  });

  factory VistaDelPresupuesto.desdeJson(Map<String, Object?> json) {
    final ejercicio = json['ejercicio']! as _Json;
    final cifras = json['cifras']! as _Json;
    return VistaDelPresupuesto(
      anio: ejercicio['anio']! as int,
      estado: ejercicio['estado']! as String,
      periodos: [
        for (final p in (json['periodos']! as List<Object?>).cast<_Json>())
          (desde: p['mes_desde']! as int, hasta: p['mes_hasta']! as int),
      ],
      lineas: [
        for (final l in (json['lineas']! as List<Object?>).cast<_Json>())
          _lineaDe(l),
      ],
      cuentas: [
        for (final c in (json['cuentas']! as List<Object?>).cast<_Json>())
          (cuenta: c['cuenta']! as String, fila: _filaDe(c)),
      ],
      total: Montos.desdeJson(json['total']! as _Json),
      cifras: (
        total: montoDesdeJson(cifras['total']),
        compartido: montoDesdeJson(cifras['compartido']),
        lineas: cifras['lineas']! as int,
        cuentas: cifras['cuentas']! as int,
        responsables: cifras['responsables']! as int,
      ),
    );
  }

  static LineaDeLaVista _lineaDe(_Json json) => (
    linea: LineaDeDetalle.desdeJson(json),
    fila: _filaDe(json),
    ajustes: [
      for (final a in (json['ajustes']! as List<Object?>).cast<_Json>())
        (
          ajusteId: a['ajuste_id']! as String,
          tipo: a['tipo']! as String,
          motivo: a['motivo']! as String,
          mes: a['mes']! as int,
          monto: montoDesdeJson(a['monto']),
        ),
    ],
    vigente: Montos.desdeJson(json['vigente']! as _Json),
  );

  static FilaDeLaVista _filaDe(_Json json) =>
      (montos: Montos.desdeJson(json), anterior: _montoONull(json['anterior']));

  final int anio;

  /// `BORRADOR` o `APROBADO`.
  final String estado;
  final List<Periodo> periodos;
  final List<LineaDeLaVista> lineas;

  /// Una por cuenta, también la del año anterior que hoy no tiene líneas
  /// (D66): sale en cero para que se note que falta.
  final List<({String cuenta, FilaDeLaVista fila})> cuentas;
  final Montos total;
  final Cifras cifras;

  bool get estaVacio => lineas.isEmpty && cuentas.isEmpty;
}
