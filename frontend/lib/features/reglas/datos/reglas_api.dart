import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/reglas/datos/leer_lista.dart';
import 'package:maat_presupuesto/features/reglas/datos/receptor.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/datos/version_nueva.dart';

final reglasApiProvider = Provider<ReglasApi>(
  (ref) => ReglasApi(ref.watch(clienteHttpProvider)),
);

String rutaDeLasReglas(String empresaId, int anio) =>
    '/empresas/$empresaId/ejercicios/$anio/reglas';

/// Habla con la API de las reglas. Un error sube como `ErrorDeApi`, con el
/// mensaje que la pantalla muestra tal cual.
class ReglasApi {
  const ReglasApi(this._cliente);

  final ClienteHttp _cliente;

  /// Las versiones del ejercicio, vigentes y reemplazadas, por genérico,
  /// cuenta y mes; en el mismo mes, la vigente primero.
  Future<List<VersionDeRegla>> listarVersiones(
    String empresaId,
    int anio,
  ) async {
    final json = await _cliente.obtener(rutaDeLasReglas(empresaId, anio));
    return leerLista(json, VersionDeRegla.desdeJson);
  }

  /// Una versión nueva desde un mes abierto (D79). La API la revisa con
  /// `validar_regla`, y un rechazo sube con su mensaje.
  Future<void> crearVersion(
    String empresaId,
    int anio,
    VersionNueva version,
  ) async {
    await _cliente.enviar(
      rutaDeLasReglas(empresaId, anio),
      cuerpo: version.aJson(),
    );
  }

  /// Los centros de la empresa que pueden recibir de una regla, en el orden
  /// de la API; los demás no se ofrecen en el editor.
  Future<List<Receptor>> listarReceptores(String empresaId) async {
    final json = await _cliente.obtener('/empresas/$empresaId/centros');
    return [
      for (final centro in leerLista(json, (centro) => centro))
        if (centro['recibe_de_reglas']! as bool) Receptor.desdeJson(centro),
    ];
  }
}
