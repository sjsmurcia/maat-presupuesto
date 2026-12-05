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
final class EnVistaPrevia extends PasoDeLaCarga {
  const EnVistaPrevia(this.archivo, this.vista);

  final ArchivoElegido archivo;
  final VistaPrevia vista;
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

  Future<void> confirmar() async {
    final paso = state;
    if (paso is! EnVistaPrevia) return;
    try {
      await _api.cargar(_ruta, paso.archivo);
      state = Cargado(paso.archivo, paso.vista);
      // La carga nueva es la vigente del mes, y la anterior, reemplazada.
      ref.invalidate(historialDelRealProvider);
    } on ErrorDeApi catch (error) {
      state = SinArchivo(error.mensaje);
    }
  }

  RealApi get _api => ref.read(realApiProvider);

  /// La pantalla solo deja subir con un ejercicio actual.
  String get _ruta {
    final empresa = ref.read(empresaElegidaProvider)!;
    return rutaDelReal(empresa.id, empresa.ejercicioActual!);
  }
}
