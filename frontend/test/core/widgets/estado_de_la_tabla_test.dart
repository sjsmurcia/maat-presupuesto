import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/estado_de_la_tabla.dart';

import 'montar.dart';

const _titulo = 'No se pudo cargar el catálogo';

Future<List<String>> _montarFallo(WidgetTester tester, Object error) async {
  final reintentos = <String>[];
  await montar(
    tester,
    FalloDeCarga(
      titulo: _titulo,
      error: error,
      alReintentar: () => reintentos.add('reintentar'),
    ),
  );
  return reintentos;
}

void main() {
  testWidgets('con un ErrorDeApi, dice su mensaje tal cual', (tester) async {
    // Arrange y Act
    await _montarFallo(tester, const ErrorDeApi(404, 'No existe la empresa'));

    // Assert
    expect(find.text(_titulo), findsOneWidget);
    expect(find.text('No existe la empresa'), findsOneWidget);
  });

  testWidgets('con otro error, dice que el servidor no respondió', (
    tester,
  ) async {
    // Arrange y Act
    await _montarFallo(tester, Exception('corte de red'));

    // Assert
    expect(
      find.text('El servidor no respondió. Vuelve a intentarlo en un momento.'),
      findsOneWidget,
    );
  });

  testWidgets('«Reintentar» llama a alReintentar una vez', (tester) async {
    // Arrange
    final reintentos = await _montarFallo(tester, Exception('corte de red'));

    // Act
    await tester.tap(find.widgetWithText(OutlinedButton, 'Reintentar'));

    // Assert
    expect(reintentos, ['reintentar']);
  });
}
