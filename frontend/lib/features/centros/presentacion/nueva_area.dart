import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/presentacion/dialogo_de_area_nueva.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// «Nueva área»: agrega una a mano, después del archivo (D39). Sin
/// catalogo.editar, o mientras el catálogo no ha llegado, se ve atenuada:
/// nunca se esconde (D52).
class BotonDeNuevaArea extends ConsumerWidget {
  const BotonDeNuevaArea({
    required this.empresa,
    required this.catalogo,
    super.key,
  });

  final EmpresaElegida empresa;

  /// De donde se elige su área superior; null mientras carga.
  final CatalogoDeCentros? catalogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = this.catalogo;
    return AccionAtenuable(
      texto: 'Nueva área',
      icono: Symbols.add,
      alto: MedidasMaat.botonCabecera,
      alTocar: empresa.tienePermiso(_permisoEditar) && catalogo != null
          ? () => unawaited(_agregar(context, ref, catalogo))
          : null,
    );
  }

  /// Al agregarla, el catálogo se vuelve a pedir con el área nueva.
  Future<void> _agregar(
    BuildContext context,
    WidgetRef ref,
    CatalogoDeCentros catalogo,
  ) async {
    final api = ref.read(centrosApiProvider);
    final pedido = catalogoDeCentrosProvider(empresa.id);
    final esAgregada = await agregarAreaConDialogo(
      context,
      areas: catalogo.areas,
      agregar: (area) => api.agregarArea(empresa.id, area),
    );
    if (esAgregada && context.mounted) ref.invalidate(pedido);
  }
}
