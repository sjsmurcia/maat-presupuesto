import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajuste.dart';

/// De qué empresa y de qué año son los ajustes.
typedef EjercicioDeLosAjustes = ({String empresaId, int anio});

/// Un movimiento del ajuste que se registra: la línea, el mes y el monto,
/// positivo si sube y negativo si baja.
typedef MovimientoNuevo = ({String lineaId, int mes, Decimal monto});

final ajustesApiProvider = Provider<AjustesApi>(
  (ref) => AjustesApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de los ajustes. Un rechazo sube como `ErrorDeApi`, sin
/// tocarlo, para que la pantalla muestre su mensaje tal cual. Registrar y
/// revisar no leen la respuesta: la pantalla vuelve a pedir la lista.
class AjustesApi {
  const AjustesApi(this._cliente);

  final ClienteHttp _cliente;

  /// Todos los del ejercicio, en el orden en que se registraron: ninguno se
  /// borra (D115).
  Future<List<Ajuste>> listar(EjercicioDeLosAjustes ejercicio) async {
    final respuesta = await _cliente.obtener(_ruta(ejercicio));
    return (respuesta! as List<Object?>)
        .map((json) => Ajuste.desdeJson(json! as Map<String, Object?>))
        .toList();
  }

  /// Queda pendiente: el vigente cambia cuando otro usuario lo aprueba (D116).
  /// El monto va como texto y sin redondear: los decimales los revisa la API.
  Future<void> registrar(
    EjercicioDeLosAjustes ejercicio, {
    required String tipo,
    required String motivo,
    required List<MovimientoNuevo> movimientos,
  }) => _cliente.enviar(
    _ruta(ejercicio),
    cuerpo: {
      'tipo': tipo,
      'motivo': motivo,
      'movimientos': [
        for (final m in movimientos)
          {'linea_id': m.lineaId, 'mes': m.mes, 'monto': m.monto.toString()},
      ],
    },
  );

  Future<void> aprobar(EjercicioDeLosAjustes ejercicio, String ajusteId) =>
      _cliente.enviar('${_ruta(ejercicio)}/$ajusteId/aprobar');

  Future<void> rechazar(
    EjercicioDeLosAjustes ejercicio,
    String ajusteId, {
    required String motivo,
  }) => _enviarConMotivo(ejercicio, ajusteId, 'rechazar', motivo);

  /// Registra el ajuste al revés, que pasa por la misma aprobación (D115).
  Future<void> anular(
    EjercicioDeLosAjustes ejercicio,
    String ajusteId, {
    required String motivo,
  }) => _enviarConMotivo(ejercicio, ajusteId, 'anular', motivo);

  Future<void> _enviarConMotivo(
    EjercicioDeLosAjustes ejercicio,
    String ajusteId,
    String accion,
    String motivo,
  ) => _cliente.enviar(
    '${_ruta(ejercicio)}/$ajusteId/$accion',
    cuerpo: {'motivo': motivo},
  );

  String _ruta(EjercicioDeLosAjustes ejercicio) =>
      '/empresas/${ejercicio.empresaId}/ejercicios/${ejercicio.anio}/ajustes';
}
