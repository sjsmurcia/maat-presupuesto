import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/archivos/plantilla_e_importacion.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/presupuesto_api.dart';
import 'package:material_symbols_icons/symbols.dart';

/// «Descargar la plantilla»: el archivo del borrador con las líneas del año
/// anterior aprobado de las áreas del usuario (D35 y D36).
class BotonDeLaPlantilla extends ConsumerWidget {
  const BotonDeLaPlantilla({
    required this.ejercicio,
    required this.alTerminar,
    super.key,
  });

  final ClaveDelEjercicio ejercicio;

  /// Con el rechazo de la API, tal cual, o con null si se guardó.
  final ValueChanged<String?> alTerminar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: () => unawaited(_descargar(ref)),
      icon: const Icon(Symbols.download),
      label: const Text('Descargar la plantilla'),
    );
  }

  Future<void> _descargar(WidgetRef ref) async {
    final api = ref.read(presupuestoApiProvider);
    alTerminar(
      await guardarLaPlantilla(
        ref.read(guardarArchivoProvider),
        nombre: 'presupuesto-${ejercicio.anio}.xlsx',
        descargar: () => api.descargarPlantilla(
          empresaId: ejercicio.empresaId,
          anio: ejercicio.anio,
        ),
      ),
    );
  }
}
