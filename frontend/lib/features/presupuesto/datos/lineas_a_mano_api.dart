import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajuste.dart';

typedef _Json = Map<String, Object?>;

/// De qué empresa y de qué año son las líneas.
typedef EjercicioDeLasLineas = ({String empresaId, int anio});

/// Lo que se puede elegir en una línea nueva, cada código o id con lo que se
/// ve: las cuentas que reciben presupuesto, los genéricos activos con el
/// área dueña (D9) y las áreas activas (D58). Si la línea vale lo dice la API.
typedef OpcionesDeLaLinea = ({
  Map<String, ({String nombre, bool seReparte})> cuentas,
  Map<String, ({String nombre, String areaId})> genericos,
  Map<String, String> areas,
});

/// Una línea nueva con el total del año, que la API reparte parejo en los
/// 12 meses (D56), o con sus 12 meses: uno de los dos.
typedef LineaNueva = ({
  LineaPropuesta linea,
  Decimal? total,
  List<Decimal>? montos,
});

final lineasAManoApiProvider = Provider<LineasAManoApi>(
  (ref) => LineasAManoApi(ref.watch(clienteHttpProvider)),
);

/// La captura a mano del borrador (D35). Un rechazo sube como `ErrorDeApi`,
/// sin tocarlo, para que la pantalla muestre su mensaje tal cual.
class LineasAManoApi {
  const LineasAManoApi(this._cliente);

  final ClienteHttp _cliente;

  /// Pide los catálogos uno tras otro: en paralelo, `.wait` envuelve el
  /// `ErrorDeApi`. Leerlos solo pide acceso a la empresa (D52).
  Future<OpcionesDeLaLinea> opciones(String empresaId) async {
    final cuentas = await _lista('/empresas/$empresaId/cuentas');
    final centros = await _lista('/empresas/$empresaId/centros');
    final areas = await _lista('/empresas/$empresaId/areas');
    return (
      cuentas: {
        for (final c in cuentas)
          if (c['recibe_presupuesto'] == true)
            c['codigo']! as String: (
              nombre: c['nombre']! as String,
              seReparte: c['se_reparte'] == true,
            ),
      },
      genericos: {
        for (final c in centros)
          if (c['tipo'] == 'GENERICO' && c['activo'] == true)
            c['codigo']! as String: (
              nombre: c['nombre']! as String,
              areaId: c['area_id']! as String,
            ),
      },
      areas: {
        for (final a in areas)
          if (a['activa'] == true) a['id']! as String: a['nombre']! as String,
      },
    );
  }

  /// No lee la respuesta: la pantalla vuelve a pedir el presupuesto. Los
  /// montos van como texto, sin pasar por un `double`.
  Future<void> agregar(EjercicioDeLasLineas ejercicio, LineaNueva nueva) {
    final (:linea, :total, :montos) = nueva;
    return _cliente.enviar(
      _lineas(ejercicio),
      cuerpo: {
        'cuenta': linea.cuenta,
        'descripcion': linea.descripcion,
        'area_id': linea.areaId,
        'generico': linea.generico,
        if (total != null) 'total': total.toString(),
        if (montos != null) 'montos': [for (final m in montos) m.toString()],
      },
    );
  }

  /// Reemplaza los 12 meses, por ejemplo para llevar el décimo cuarto a
  /// junio (D56).
  Future<void> moverMeses(
    EjercicioDeLasLineas ejercicio,
    String lineaId,
    List<Decimal> montos,
  ) => _cliente.reemplazar(
    '${_lineas(ejercicio)}/$lineaId/montos',
    cuerpo: {
      'montos': [for (final m in montos) m.toString()],
    },
  );

  /// Con sus montos: en el borrador, la captura es para corregir (D59).
  Future<void> borrar(EjercicioDeLasLineas ejercicio, String lineaId) =>
      _cliente.borrar('${_lineas(ejercicio)}/$lineaId');

  Future<List<_Json>> _lista(String ruta) async =>
      ((await _cliente.obtener(ruta))! as List<Object?>).cast<_Json>();

  String _lineas(EjercicioDeLasLineas ejercicio) =>
      '/empresas/${ejercicio.empresaId}/ejercicios/${ejercicio.anio}/lineas';
}
