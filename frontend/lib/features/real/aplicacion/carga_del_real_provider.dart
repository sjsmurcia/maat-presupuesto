import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/real/aplicacion/historial_del_real_provider.dart';
import 'package:maat_presupuesto/features/real/datos/real_api.dart';
import 'package:maat_presupuesto/features/real/datos/vista_previa.dart';

/// En qué paso va la carga del real del mes abierto.
sealed class PasoDeLaCarga {
  const PasoDeLaCarga();
}

/// Todavía no hay archivo, o la API rechazó el último con [rechazo].
final class SinArchivo extends PasoDeLaCarga {
  const SinArchivo([this.rechazo]);

  final String? rechazo;
}

/// El archivo leído con su vista previa: todavía no se guardó nada (D40).
/// Con [estaConfirmando], su carga ya va en camino a la API.
final class EnVistaPrevia extends PasoDeLaCarga {
  const EnVistaPrevia(this.archivo, this.vista, {this.estaConfirmando = false});

  final ArchivoElegido archivo;
  final VistaPrevia vista;
  final bool estaConfirmando;
}

/// La API guardó el archivo como el real del mes.
final class Cargado extends PasoDeLaCarga {
  const Cargado(this.archivo, this.vista);

  final ArchivoElegido archivo;
  final VistaPrevia vista;
}

/// Se descarta al salir de la pantalla: al volver se empieza sin archivo.
final NotifierProvider<CargaDelRealNotifier, PasoDeLaCarga>
cargaDelRealProvider = NotifierProvider.autoDispose(CargaDelRealNotifier.new);

class CargaDelRealNotifier extends Notifier<PasoDeLaCarga> {
  @override
  PasoDeLaCarga build() => const SinArchivo();

  /// Con el archivo que se elija, pide su vista previa; si se cierra el
  /// diálogo sin elegir, todo queda como estaba.
  Future<void> elegirArchivo(ElegirArchivo elegir) async {
    final archivo = await elegir(extensionesDelReal);
    if (archivo != null) await _verVistaPrevia(archivo);
  }

  Future<void> _verVistaPrevia(ArchivoElegido archivo) async {
    try {
      final vista = await _api.verVistaPrevia(_ruta, archivo);
      state = EnVistaPrevia(archivo, vista);
    } on ErrorDeApi catch (error) {
      state = SinArchivo(error.mensaje);
    }
  }

  /// Mientras la carga va en camino, otro `confirmar` no la manda de nuevo.
  Future<void> confirmar() async {
    final paso = state;
    if (paso is! EnVistaPrevia || paso.estaConfirmando) return;
    state = EnVistaPrevia(paso.archivo, paso.vista, estaConfirmando: true);
    final siguiente = await _cargar(paso);
    if (!ref.mounted) return;
    state = siguiente;
    // La carga nueva es la vigente del mes, y la anterior, reemplazada.
    if (siguiente is Cargado) ref.invalidate(historialDelRealProvider);
  }

  /// Un fallo sin mensaje de la API, como un corte de red, vuelve a dejar
  /// confirmar y sigue su camino: no se disfraza de rechazo.
  Future<PasoDeLaCarga> _cargar(EnVistaPrevia paso) async {
    try {
      await _api.cargar(_ruta, paso.archivo);
      return Cargado(paso.archivo, paso.vista);
    } on ErrorDeApi catch (error) {
      return SinArchivo(error.mensaje);
    } on Object {
      if (ref.mounted) state = paso;
      rethrow;
    }
  }

  RealApi get _api => ref.read(realApiProvider);

  /// La pantalla solo deja subir con un ejercicio actual.
  String get _ruta {
    final empresa = ref.read(empresaElegidaProvider)!;
    return rutaDelReal(empresa.id, empresa.ejercicioActual!);
  }
}
