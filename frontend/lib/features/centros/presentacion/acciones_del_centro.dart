import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/presentacion/dialogo_del_centro.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// Lo que se hace a mano con un centro, sin borrarlo nunca (D39). Sin
/// catalogo.editar se ve atenuado y no hace nada (D52).
class AccionesDelCentro extends ConsumerWidget {
  const AccionesDelCentro(
    this.centro, {
    required this.catalogo,
    required this.empresa,
    super.key,
  });

  final Centro centro;

  /// De donde se eligen su superior y su área al editarlo.
  final CatalogoDeCentros catalogo;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puedeEditar = empresa.tienePermiso(_permisoEditar);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        BotonDeFila(
          icono: Symbols.edit,
          ayuda: 'Editar ${centro.codigo}',
          alTocar: puedeEditar
              ? () => unawaited(_hacer(context, ref, _editar))
              : null,
        ),
        BotonDeFila(
          icono: Symbols.block,
          ayuda: 'Inactivar ${centro.codigo}',
          alTocar: puedeEditar && centro.activo
              ? () => unawaited(_hacer(context, ref, _inactivar))
              : null,
        ),
      ],
    );
  }

  /// Hace la [accion] y, si la API la aceptó, vuelve a pedir el catálogo.
  Future<void> _hacer(
    BuildContext context,
    WidgetRef ref,
    Future<bool> Function(BuildContext context, CentrosApi api) accion,
  ) async {
    final catalogo = catalogoDeCentrosProvider(empresa.id);
    final esHecha = await accion(context, ref.read(centrosApiProvider));
    if (esHecha && context.mounted) ref.invalidate(catalogo);
  }

  /// Cambia lo que puede cambiar; el código no (D125).
  Future<bool> _editar(BuildContext context, CentrosApi api) =>
      editarCentroConDialogo(
        context,
        centro: centro,
        catalogo: catalogo,
        guardar: (datos) => api.cambiarCentro(empresa.id, centro.codigo, datos),
      );

  /// Con una regla vigente o una línea que lo usa, o con centros activos
  /// debajo, el 409 de la API los nombra en el diálogo (D123 y D124).
  Future<bool> _inactivar(BuildContext context, CentrosApi api) =>
      confirmarYEnviar(
        context,
        titulo: '¿Inactivar el centro ${centro.codigo}?',
        mensaje:
            '${centro.nombre} conserva su historia, pero ya no recibe nada '
            'nuevo. No se borra.',
        verbo: 'Inactivar',
        enviar: () => api.inactivarCentro(empresa.id, centro.codigo),
      );
}
