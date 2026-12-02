import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';

/// Monta una pieza sola con el tema claro de Maat, como cuerpo de la
/// pantalla, para probarla sin router ni providers.
Future<void> montar(WidgetTester tester, Widget pieza) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: temaMaat(TokensMaat.claro, Brightness.light),
      home: Scaffold(body: pieza),
    ),
  );
}
