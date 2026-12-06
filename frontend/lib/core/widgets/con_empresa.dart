import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/widgets/maat_estado.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Arma la pantalla con la empresa elegida. Sin empresa no hay a qué ruta
/// llamar (`/empresas/{id}/…`), así que muestra el estado con la salida a
/// elegirla, en vez de llamar a la API.
class ConEmpresa extends ConsumerWidget {
  const ConEmpresa({required this.pantalla, super.key});

  final Widget Function(EmpresaElegida empresa) pantalla;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empresa = ref.watch(empresaElegidaProvider);
    if (empresa != null) return pantalla(empresa);
    return Padding(
      padding: MedidasMaat.cabeceraPadding,
      child: MaatEstado(
        icono: Symbols.domain,
        titulo: 'Elige una empresa',
        cuerpo:
            'Esta pantalla muestra los datos de la empresa en la que '
            'trabajas.',
        acciones: [
          FilledButton(
            onPressed: () => context.go('/empresa'),
            child: const Text('Elegir empresa'),
          ),
        ],
      ),
    );
  }
}
