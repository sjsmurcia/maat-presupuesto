import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';

import 'montar_pantalla.dart';

/// Muestra lo que una pantalla lee de la sesión y del cliente.
class _Lectora extends ConsumerWidget {
  const _Lectora();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empresa = ref.watch(empresaElegidaProvider)!;
    return FutureBuilder(
      future: ref.read(clienteHttpProvider).obtener('/empresas/emp-demo/x'),
      builder: (_, respuesta) =>
          Text('${empresa.id} ${empresa.mesAbierto} ${respuesta.data}'),
    );
  }
}

void main() {
  testWidgets('montarPantalla deja la empresa demo y responde con el falso', (
    tester,
  ) async {
    // Arrange y Act
    await montarPantalla(
      tester,
      const _Lectora(),
      respuestas: {'/empresas/emp-demo/x': 'listo'},
    );
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('emp-demo 10 listo'), findsOneWidget);
  });
}
