import 'package:decimal/decimal.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';

typedef _Json = Map<String, Object?>;

/// Lo que identifica la línea de detalle que un movimiento propone crear:
/// nace al aprobar el ajuste, con original en cero (D114).
typedef LineaPropuesta = ({
  String cuenta,
  String descripcion,
  String areaId,
  String? generico,
});

/// Lo que un ajuste sube (monto positivo) o baja (negativo) una línea en un
/// mes. La línea es null mientras el movimiento propone una nueva.
typedef MovimientoDeAjuste = ({
  String? lineaId,
  int mes,
  Decimal monto,
  LineaPropuesta? lineaNueva,
});

/// Un ajuste del presupuesto aprobado: un documento con sus movimientos
/// bajo un solo motivo, que se aprueba o se rechaza completo (D117).
class Ajuste {
  const Ajuste({
    required this.id,
    required this.tipo,
    required this.estado,
    required this.motivo,
    required this.anulaId,
    required this.registradoPor,
    required this.registradoEn,
    required this.aprobadoPor,
    required this.rechazadoPor,
    required this.motivoDelRechazo,
    required this.movimientos,
  });

  factory Ajuste.desdeJson(Map<String, Object?> json) => Ajuste(
    id: json['id']! as String,
    tipo: json['tipo']! as String,
    estado: json['estado']! as String,
    motivo: json['motivo']! as String,
    anulaId: json['anula_id'] as String?,
    registradoPor: json['registrado_por']! as String,
    registradoEn: DateTime.parse(json['registrado_en']! as String),
    aprobadoPor: json['aprobado_por'] as String?,
    rechazadoPor: json['rechazado_por'] as String?,
    motivoDelRechazo: json['motivo_del_rechazo'] as String?,
    movimientos: [
      for (final m in (json['movimientos']! as List<Object?>).cast<_Json>())
        _movimientoDe(m),
    ],
  );

  final String id;

  /// `TRASLADO`, `AUMENTO` o `REBAJA` (D32).
  final String tipo;

  /// `PENDIENTE`, `APROBADO` o `RECHAZADO`: solo el aprobado cambia el
  /// vigente (D116).
  final String estado;
  final String motivo;

  /// El ajuste que este anula con sus movimientos al revés (D115).
  final String? anulaId;

  /// El correo de quien lo registró, y cuándo.
  final String registradoPor;
  final DateTime registradoEn;
  final String? aprobadoPor;
  final String? rechazadoPor;
  final String? motivoDelRechazo;
  final List<MovimientoDeAjuste> movimientos;
}

MovimientoDeAjuste _movimientoDe(_Json json) {
  final propuesta = json['linea_nueva'] as _Json?;
  return (
    lineaId: json['linea_id'] as String?,
    mes: json['mes']! as int,
    monto: montoDesdeJson(json['monto']),
    lineaNueva: propuesta == null
        ? null
        : (
            cuenta: propuesta['cuenta']! as String,
            descripcion: propuesta['descripcion']! as String,
            areaId: propuesta['area_id']! as String,
            generico: propuesta['generico'] as String?,
          ),
  );
}
