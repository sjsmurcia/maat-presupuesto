import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/archivos/plantilla_e_importacion.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/dialogo_de_importar.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// Cómo se nombra lo de cada árbol: «el área» lleva «el» y «las».
typedef _Palabras = ({
  String el,
  String los,
  String ninguno,
  String uno,
  String varios,
});

const Map<Arbol, _Palabras> _palabras = {
  Arbol.centros: (
    el: 'el',
    los: 'los',
    ninguno: 'ninguno',
    uno: 'centro',
    varios: 'centros',
  ),
  Arbol.areas: (
    el: 'el',
    los: 'las',
    ninguno: 'ninguna',
    uno: 'área',
    varios: 'áreas',
  ),
};

/// «Plantilla» del árbol de la pestaña (D121). Sin catalogo.editar se ve
/// atenuada: nunca se esconde (D52).
class BotonDeLaPlantillaDelArbol extends ConsumerWidget {
  const BotonDeLaPlantillaDelArbol({
    required this.empresa,
    required this.arbol,
    required this.alTerminar,
    super.key,
  });

  final EmpresaElegida empresa;
  final Arbol arbol;

  /// Con el rechazo de la API, tal cual, o con null si se guardó.
  final ValueChanged<String?> alTerminar;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Plantilla',
    icono: Symbols.download,
    alto: MedidasMaat.botonCabecera,
    esSecundaria: true,
    alTocar: empresa.tienePermiso(_permisoEditar)
        ? () => unawaited(_descargar(ref))
        : null,
  );

  Future<void> _descargar(WidgetRef ref) async {
    final api = ref.read(centrosApiProvider);
    alTerminar(
      await guardarLaPlantilla(
        ref.read(guardarArchivoProvider),
        nombre: 'plantilla-${arbol.name}.xlsx',
        descargar: () => api.descargarPlantilla(empresa.id, arbol),
      ),
    );
  }
}

/// «Importar» el árbol de la pestaña: elige el archivo, muestra su vista
/// previa y, al confirmar, agrega lo nuevo entero o nada (D39, D40 y
/// D119). Sin catalogo.editar se ve atenuado: nunca se esconde (D52).
class BotonDeImportarElArbol extends ConsumerWidget {
  const BotonDeImportarElArbol({
    required this.empresa,
    required this.arbol,
    super.key,
  });

  final EmpresaElegida empresa;
  final Arbol arbol;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AccionAtenuable(
    texto: 'Importar',
    icono: Symbols.upload,
    alto: MedidasMaat.botonCabecera,
    esSecundaria: true,
    alTocar: empresa.tienePermiso(_permisoEditar)
        ? () => unawaited(_importar(context, ref))
        : null,
  );

  /// Al agregarse, el catálogo se vuelve a pedir con lo nuevo.
  Future<void> _importar(BuildContext context, WidgetRef ref) async {
    final api = ref.read(centrosApiProvider);
    final palabras = _palabras[arbol]!;
    final importado = await elegirEImportar(
      context,
      ref.read(elegirArchivoProvider),
      (archivo) => (
        titulo: 'Importar ${palabras.varios}',
        archivo: archivo.nombre,
        nota: _notaDe(palabras),
        verVistaPrevia: () async => vistaDelArbol(
          arbol,
          await api.verVistaPrevia(empresa.id, arbol, archivo),
        ),
        importar: () => api.importar(empresa.id, arbol, archivo),
      ),
    );
    if (importado && context.mounted) {
      ref.invalidate(catalogoDeCentrosProvider(empresa.id));
    }
  }
}

String _notaDe(_Palabras palabras) =>
    'Con una fila con error no se agrega ${palabras.ninguno}. Un código que '
    'ya existe es un error de su fila: ${palabras.los} ${palabras.varios} '
    'que ya tienes no cambian.';

/// Lo que dice el diálogo de lo que entraría en [arbol].
VistaPreviaDelArchivo vistaDelArbol(Arbol arbol, VistaPreviaDelArbol vista) {
  final (:el, :los, ninguno: _, :uno, :varios) = _palabras[arbol]!;
  final cantidad = formatearCantidad(vista.cantidad);
  final esUno = vista.cantidad == 1;
  final yaTienes = '$los que ya tienes no cambian';
  return (
    resumen: esUno
        ? '${_conMayuscula(el)} $uno está bien. Se agrega al catálogo; '
              '$yaTienes.'
        : '${_conMayuscula(los)} $cantidad $varios están bien. Se agregan '
              'al catálogo; $yaTienes.',
    verbo: switch (vista) {
      VistaPreviaDelArbol(errores: [_, ...]) => 'Agregar $los $varios',
      _ when esUno => 'Agregar $el $uno',
      _ => 'Agregar $los $cantidad $varios',
    },
    errores: vista.errores,
  );
}

String _conMayuscula(String palabra) =>
    palabra[0].toUpperCase() + palabra.substring(1);
