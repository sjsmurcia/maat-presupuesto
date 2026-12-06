import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';
import 'package:maat_presupuesto/features/cierre/datos/foto_del_cierre.dart';

final NotifierProvider<MesElegido, int> mesElegidoProvider =
    NotifierProvider.autoDispose(MesElegido.new);

/// El mes que se ve: al entrar, el abierto; con los 12 cerrados, diciembre.
class MesElegido extends Notifier<int> {
  @override
  int build() =>
      ref.watch(empresaElegidaProvider)?.mesAbierto ?? DateTime.monthsPerYear;

  int get mes => state;

  set mes(int mes) => state = mes;
}

typedef MesDelCierre = ({String empresa, int anio, int mes});

typedef VistaDelMes = ({FotoDelCierre foto, Map<String, String> areas});

/// La foto de un mes con el nombre de cada área. Un error de la API no se
/// arregla reintentando: la pantalla muestra su mensaje.
final FutureProviderFamily<VistaDelMes, MesDelCierre> vistaDelMesProvider =
    FutureProvider.autoDispose.family(
      (ref, mes) async {
        final api = ref.watch(cierreApiProvider);
        final foto = await api.verFoto(mes.empresa, mes.anio, mes.mes);
        return (foto: foto, areas: await api.verNombresDeAreas(mes.empresa));
      },
      retry: (_, _) => null,
    );
