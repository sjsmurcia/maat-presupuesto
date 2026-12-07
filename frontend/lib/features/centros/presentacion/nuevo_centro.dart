import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/accion_atenuable.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/presentacion/dialogo_del_centro.dart';
import 'package:material_symbols_icons/symbols.dart';

const _permisoEditar = 'catalogo.editar';

/// «Nuevo centro»: agrega uno a mano, después del archivo (D39). Sin
/// catalogo.editar, o mientras el catálogo no ha llegado, se ve atenuado:
/// nunca se esconde (D52).
class BotonDeNuevoCentro extends ConsumerWidget {
  const BotonDeNuevoCentro({
    required this.empresa,
    required this.catalogo,
    super.key,
  });

  final EmpresaElegida empresa;

  /// De donde se eligen su superior y su área; null mientras carga.
  final CatalogoDeCentros? catalogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = this.catalogo;
    return AccionAtenuable(
      texto: 'Nuevo centro',
      icono: Symbols.add,
      alto: MedidasMaat.botonCabecera,
      alTocar: empresa.tienePermiso(_permisoEditar) && catalogo != null
          ? () => unawaited(_agregar(context, ref, catalogo))
          : null,
    );
  }

  /// Al agregarlo, el catálogo se vuelve a pedir con el centro nuevo.
  Future<void> _agregar(
    BuildContext context,
    WidgetRef ref,
    CatalogoDeCentros catalogo,
  ) async {
    final api = ref.read(centrosApiProvider);
    final pedido = catalogoDeCentrosProvider(empresa.id);
    final esAgregado = await agregarCentroConDialogo(
      context,
      catalogo: catalogo,
      agregar: (codigo, datos) => api.agregarCentro(empresa.id, codigo, datos),
    );
    if (esAgregado && context.mounted) ref.invalidate(pedido);
  }
}
