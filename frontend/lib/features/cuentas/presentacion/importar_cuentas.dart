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
import 'package:maat_presupuesto/features/cuentas/aplicacion/catalogo_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuentas_api.dart';
import 'package:maat_presupuesto/features/cuentas/datos/vista_previa_de_cuentas.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';
const _nota =
    'Con una fila con error no se agrega ninguna. Un código que ya existe es '
    'un error de su fila: las cuentas que ya tienes no cambian.';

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

/// «Importar catálogo»: elige el archivo, muestra su vista previa y, al
/// confirmar, agrega sus cuentas enteras o ninguna (D39, D40 y D119). Sin
/// catalogo.editar se ve atenuado: nunca se esconde (D52).
class BotonDeImportarCuentas extends ConsumerWidget {
  const BotonDeImportarCuentas({required this.empresa, super.key});

  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AccionAtenuable(
      texto: 'Importar catálogo',
      icono: Symbols.upload,
      alto: MedidasMaat.botonCabecera,
      alTocar: empresa.tienePermiso(_permisoEditar)
          ? () => unawaited(_importar(context, ref))
          : null,
    );
  }

  /// Al agregarse, el catálogo se vuelve a pedir con las cuentas nuevas.
  Future<void> _importar(BuildContext context, WidgetRef ref) async {
    final api = ref.read(cuentasApiProvider);
    final importado = await elegirEImportar(
      context,
      ref.read(elegirArchivoProvider),
      (archivo) => (
        titulo: 'Importar catálogo',
        archivo: archivo.nombre,
        nota: _nota,
        verVistaPrevia: () async =>
            vistaDeLasCuentas(await api.verVistaPrevia(empresa.id, archivo)),
        importar: () => api.importar(empresa.id, archivo),
      ),
    );
    if (importado && context.mounted) {
      ref.invalidate(catalogoDeCuentasProvider(empresa.id));
    }
  }
}

/// Lo que dice el diálogo de las cuentas que entrarían.
VistaPreviaDelArchivo vistaDeLasCuentas(VistaPreviaDeCuentas vista) {
  final cantidad = formatearCantidad(vista.cuentas);
  final esUna = vista.cuentas == 1;
  return (
    resumen: esUna
        ? 'La cuenta está bien. Se agrega al catálogo; las que ya tienes no '
              'cambian.'
        : 'Las $cantidad cuentas están bien: '
              '${formatearCantidad(vista.deDetalle)} de detalle. Se agregan '
              'al catálogo; las que ya tienes no cambian.',
    verbo: switch (vista) {
      VistaPreviaDeCuentas(errores: [_, ...]) => 'Agregar las cuentas',
      _ when esUna => 'Agregar la cuenta',
      _ => 'Agregar las $cantidad cuentas',
    },
    errores: vista.errores,
  );
}
