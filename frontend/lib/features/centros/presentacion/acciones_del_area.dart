import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/acciones_de_fila.dart';
import 'package:maat_presupuesto/core/widgets/confirmar_y_enviar.dart';
import 'package:maat_presupuesto/core/widgets/renombrar_con_dialogo.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// Lo que se hace a mano con un área, sin borrarla nunca (D39). Sin
/// catalogo.editar se ve atenuado y no hace nada (D52).
class AccionesDelArea extends ConsumerWidget {
  const AccionesDelArea(this.area, {required this.empresa, super.key});

  final Area area;
  final EmpresaElegida empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final puedeEditar = empresa.tienePermiso(_permisoEditar);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        BotonDeFila(
          icono: Symbols.edit,
          ayuda: 'Renombrar ${area.nombre}',
          alTocar: puedeEditar
              ? () => unawaited(_hacer(context, ref, _renombrar))
              : null,
        ),
        BotonDeFila(
          icono: Symbols.block,
          ayuda: 'Inactivar ${area.nombre}',
          alTocar: puedeEditar && area.activa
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

  /// El código no se toca: con él la nombran las plantillas (D49).
  Future<bool> _renombrar(BuildContext context, CentrosApi api) =>
      renombrarConDialogo(
        context,
        titulo: 'Renombrar el área ${area.codigo}',
        nombre: area.nombre,
        nota: 'El código no cambia: con él la nombran las plantillas.',
        guardar: (nombre) =>
            api.renombrarArea(empresa.id, area.id, nombre: nombre),
      );

  /// Sus líneas se quedan (D58). Con centros o sub-áreas activos, el 409
  /// de la API los nombra en el diálogo (D123).
  Future<bool> _inactivar(BuildContext context, CentrosApi api) =>
      confirmarYEnviar(
        context,
        titulo: '¿Inactivar el área ${area.codigo}?',
        mensaje:
            '${area.nombre} conserva sus líneas, pero ya no recibe nada '
            'nuevo. No se borra.',
        verbo: 'Inactivar',
        enviar: () => api.inactivarArea(empresa.id, area.id),
      );
}
