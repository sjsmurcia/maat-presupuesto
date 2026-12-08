import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/bases/datos/base_de_reparto.dart';

final basesDeRepartoApiProvider = Provider<BasesDeRepartoApi>(
  (ref) => BasesDeRepartoApi(ref.watch(clienteHttpProvider)),
);

/// Habla con la API de las bases de reparto. Un rechazo sube como
/// `ErrorDeApi`, con el mensaje que la pantalla muestra tal cual.
class BasesDeRepartoApi {
  const BasesDeRepartoApi(this._cliente);

  final ClienteHttp _cliente;

  /// Las bases que el usuario ve (la API las filtra por sus áreas, D87) con
  /// sus versiones del ejercicio [anio].
  Future<List<BaseDeReparto>> listarBases(String empresaId, int anio) async {
    final json = await _cliente.obtener(
      '/empresas/$empresaId/bases',
      parametros: {'anio': '$anio'},
    );
    return [
      for (final base in json! as List<Object?>)
        BaseDeReparto.desdeJson(base! as Map<String, Object?>),
    ];
  }

  Future<void> crearBase(String empresaId, String nombre) async {
    await _cliente.enviar(
      '/empresas/$empresaId/bases',
      cuerpo: {'nombre': nombre},
    );
  }

  /// Una versión nueva desde [mesDesde]; la vigente de ese mes queda
  /// reemplazada (D79). Los valores van como se escribieron, en texto.
  Future<void> cargarVersion(
    String empresaId,
    int anio,
    String baseId, {
    required int mesDesde,
    required List<ValorEscrito> valores,
  }) async {
    await _cliente.enviar(
      '/empresas/$empresaId/ejercicios/$anio/bases/$baseId/vigencias',
      cuerpo: {
        'mes_desde': mesDesde,
        'valores': [
          for (final (:destino, :valor) in valores)
            {'destino': destino, 'valor': valor},
        ],
      },
    );
  }

  /// Los centros que pueden entrar a una versión nueva: activos (D86) y de
  /// los que reciben de una regla, como lo dice la API (D81 y D91).
  Future<List<CentroQueRecibe>> listarCentrosQueReciben(
    String empresaId,
  ) async {
    final json = await _cliente.obtener('/empresas/$empresaId/centros');
    return [
      for (final centro
          in (json! as List<Object?>).cast<Map<String, Object?>>())
        if (centro['activo'] == true && centro['recibe_de_reglas'] == true)
          (
            codigo: centro['codigo']! as String,
            nombre: centro['nombre']! as String,
          ),
    ];
  }
}

typedef ValorEscrito = ({String destino, String valor});

typedef CentroQueRecibe = ({String codigo, String nombre});
