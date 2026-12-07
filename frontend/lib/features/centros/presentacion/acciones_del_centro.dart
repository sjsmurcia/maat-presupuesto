import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// Lo que se hace a mano con un centro, sin borrarlo nunca (D39). Sin
/// catalogo.editar se ve atenuado y no hace nada (D52).
class AccionesDelCentro extends ConsumerWidget {
  const AccionesDelCentro(this.centro, {required this.empresa, super.key});

  final Centro centro;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puedeEditar = empresa.tienePermiso(_permisoEditar);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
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
