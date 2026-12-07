import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/archivos/plantilla_e_importacion.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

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
