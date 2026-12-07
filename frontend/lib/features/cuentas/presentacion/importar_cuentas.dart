import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/archivos/plantilla_e_importacion.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuentas_api.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// «Descargar la plantilla» del catálogo (D39). Sin catalogo.editar se ve
/// atenuada: nunca se esconde (D52).
class BotonDeLaPlantillaDeCuentas extends ConsumerWidget {
  const BotonDeLaPlantillaDeCuentas({
    required this.empresa,
    required this.alTerminar,
    super.key,
  });

  final EmpresaElegida empresa;

  /// Con el rechazo de la API, tal cual, o con null si se guardó.
  final ValueChanged<String?> alTerminar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AccionAtenuable(
      texto: 'Descargar la plantilla',
      icono: Symbols.download,
      alto: MedidasMaat.botonCabecera,
      esSecundaria: true,
      alTocar: empresa.tienePermiso(_permisoEditar)
          ? () => unawaited(_descargar(ref))
          : null,
    );
  }

  Future<void> _descargar(WidgetRef ref) async {
    final api = ref.read(cuentasApiProvider);
    alTerminar(
      await guardarLaPlantilla(
        ref.read(guardarArchivoProvider),
        nombre: 'plantilla-cuentas.xlsx',
        descargar: () => api.descargarPlantilla(empresa.id),
      ),
    );
  }
}
