import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/archivos/plantilla_e_importacion.dart';
import 'package:maat_presupuesto/core/montos/montos.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/core/widgets/dialogo_de_importar.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/presupuesto_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_previa_de_lineas.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'presupuesto.editar';
const _nota =
    'Con una fila con error no se agrega ninguna, igual que en la carga del '
    'real. Una línea repetida (misma cuenta, descripción y responsable) es un '
    'error.';

/// «Importar líneas»: elige el archivo, muestra su vista previa y, al
/// confirmar, lo agrega entero al borrador (D35 y D40). Sin
/// presupuesto.editar se ve atenuado: nunca se esconde (D52).
class BotonDeImportar extends ConsumerWidget {
  const BotonDeImportar({
    required this.ejercicio,
    required this.empresa,
    super.key,
  });

  final ClaveDelEjercicio ejercicio;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AccionAtenuable(
      texto: 'Importar líneas',
      icono: Symbols.upload,
      alto: MedidasMaat.botonCabecera,
      alTocar: empresa.tienePermiso(_permisoEditar)
          ? () => unawaited(_importar(context, ref))
          : null,
    );
  }

  /// Al agregarse, el presupuesto se vuelve a pedir con las líneas nuevas.
  Future<void> _importar(BuildContext context, WidgetRef ref) async {
    final importado = await elegirEImportar(
      context,
      ref.read(elegirArchivoProvider),
      (archivo) => _importacionDe(ref.read(presupuestoApiProvider), archivo),
    );
    if (importado && context.mounted) {
      ref.invalidate(presupuestoProvider(ejercicio));
    }
  }

  Importacion _importacionDe(PresupuestoApi api, ArchivoElegido archivo) => (
    titulo: 'Importar líneas',
    archivo: archivo.nombre,
    nota: _nota,
    verVistaPrevia: () async => vistaDeLasLineas(
      await api.verVistaPreviaDeLineas(
        empresaId: ejercicio.empresaId,
        anio: ejercicio.anio,
        archivo: archivo,
      ),
    ),
    importar: () => api.importarLineas(
      empresaId: ejercicio.empresaId,
      anio: ejercicio.anio,
      archivo: archivo,
    ),
  );
}

/// Lo que dice el diálogo de las líneas que entrarían.
VistaPreviaDelArchivo vistaDeLasLineas(VistaPreviaDeLineas vista) {
  final total = 'L ${formatearMonto(vista.total)}';
  final cantidad = formatearCantidad(vista.lineas);
  final esUna = vista.lineas == 1;
  return (
    resumen: esUna
        ? 'La línea está bien: $total en el año. Se agrega al borrador; las '
              'que ya tienes no cambian.'
        : 'Las $cantidad líneas están bien: $total en el año. Se agregan al '
              'borrador; las que ya tienes no cambian.',
    verbo: switch (vista) {
      VistaPreviaDeLineas(errores: [_, ...]) => 'Agregar las líneas',
      _ when esUna => 'Agregar la línea',
      _ => 'Agregar las $cantidad líneas',
    },
    errores: vista.errores,
  );
}
