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

  /// Los genéricos activos de la empresa, cada código con su nombre, en el
  /// orden de la API: de ellos sale una regla nueva (D12 y D86).
  Future<Map<String, String>> listarGenericos(String empresaId) async {
    final json = await _cliente.obtener('/empresas/$empresaId/centros');
    return {
      for (final centro in leerLista(json, (centro) => centro))
        if (centro['tipo'] == 'GENERICO' && centro['activo']! as bool)
          centro['codigo']! as String: centro['nombre']! as String,
    };
  }

  /// Las cuentas que la API marca con `se_reparte`, cada código con su
  /// nombre, en su orden: la pantalla no decide qué se reparte (D85 y D91).
  Future<Map<String, String>> listarCuentasQueSeReparten(
    String empresaId,
  ) async {
    final json = await _cliente.obtener('/empresas/$empresaId/cuentas');
    return {
      for (final cuenta in leerLista(json, (cuenta) => cuenta))
        if (cuenta['se_reparte']! as bool)
          cuenta['codigo']! as String: cuenta['nombre']! as String,
    };
  }
}
