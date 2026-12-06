import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/widgets/con_empresa.dart';

import '../montar_pantalla.dart';
import 'montar.dart';

void main() {
  testWidgets('con la empresa elegida arma la pantalla con esa empresa', (
    tester,
  ) async {
    // Arrange y Act
    await montarPantalla(
      tester,
      ConEmpresa(pantalla: (empresa) => Text('Pantalla de ${empresa.id}')),
    );

    // Assert
    expect(find.text('Pantalla de emp-demo'), findsOneWidget);
  });

  testWidgets('sin empresa muestra la salida a elegirla', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      ProviderScope(
        child: ConEmpresa(pantalla: (_) => const Text('No debe verse')),
      ),
    );

    // Assert
    expect(find.text('Elige una empresa'), findsOneWidget);
    expect(find.text('Elegir empresa'), findsOneWidget);
    expect(find.text('No debe verse'), findsNothing);
  });
}
