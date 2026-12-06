import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';

/// Los dos árboles de la pantalla, aparte, como en la decisión 25: el de
/// centros y el de áreas, cada uno en su orden.
class CatalogoDeCentros {
  CatalogoDeCentros({required List<Centro> centros, required List<Area> areas})
    : centros = ordenarEnArbol(
        centros,
        clave: (centro) => centro.codigo,
        superior: (centro) => centro.codigoSuperior,
      ),
      areas = ordenarEnArbol(
        areas,
        clave: (area) => area.id,
        superior: (area) => area.areaSuperiorId,
      ),
      _nombresDeArea = {for (final area in areas) area.id: area.nombre};

  final List<EnArbol<Centro>> centros;
  final List<EnArbol<Area>> areas;
  final Map<String, String> _nombresDeArea;

  /// El área responsable de un centro se muestra por su nombre; la llave
  /// foránea asegura que existe.
  String nombreDeArea(String areaId) => _nombresDeArea[areaId] ?? '';
}

/// Los centros y las áreas de la empresa. No reintenta solo: un error de la
/// API no se arregla repitiendo la llamada, así que se muestra y la
/// pantalla ofrece reintentar.
final FutureProviderFamily<CatalogoDeCentros, String>
catalogoDeCentrosProvider = FutureProvider.autoDispose.family((
  ref,
  empresaId,
) async {
  final api = ref.watch(centrosApiProvider);
  final centros = await api.listarCentros(empresaId);
  return CatalogoDeCentros(
    centros: centros,
    areas: await api.listarAreas(empresaId),
  );
}, retry: (_, _) => null);

/// Lo que dice un fallo de carga: el mensaje de la API tal cual, o uno que
/// no afirma la causa cuando el error no vino de la API.
String mensajeDelFallo(Object error) =>
    error is ErrorDeApi ? error.mensaje : _sinCausaConocida;

const _sinCausaConocida =
    'Algo falló al cargar los centros y las áreas. Vuelve a intentarlo.';
