import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/editor_de_version.dart';

import '../../../core/montar_pantalla.dart';

const _rutaDeLasReglas = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/reglas';
final Finder _guardar = find.text('Guardar la regla');

/// Abre el editor de la regla nueva de 5203 en CC-1920, que no tiene regla.
class _AbreLaReglaNueva extends StatelessWidget {
  const _AbreLaReglaNueva();

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => unawaited(
        crearVersionConDialogo(context, (
          ejercicio: (empresaId: idEmpresaDemo, anio: anioDemo),
          mesAbierto: mesAbiertoDemo,
          gasto: (generico: 'CC-1920', cuenta: '5203'),
          desde: null,
          nombresDeBases: const {'base-metros': 'Metros cuadrados'},
        )),
      ),
      child: const Text('Abrir'),
    );
  }
}

Future<ClienteHttpFalso> _abrir(WidgetTester tester) async {
  final cliente = await montarPantalla(
    tester,
    const _AbreLaReglaNueva(),
    respuestas: ejemplosReglas,
  );
  await _tocar(tester, find.text('Abrir'));
  return cliente;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

double _opacidadDe(WidgetTester tester, Finder boton) => tester
    .widget<Opacity>(find.ancestor(of: boton, matching: find.byType(Opacity)))
    .opacity;

void main() {
  testWidgets('una regla nueva dice de qué gasto es y que hasta ahora queda '
      'centralizado', (tester) async {
    // Act
    await _abrir(tester);

    // Assert: un gasto sin regla queda en su genérico (D12).
    expect(find.text('Nueva regla del gasto 5203 en CC-1920'), findsOneWidget);
    expect(
      find.text(
        'Mientras no la tenga, lo que cae en CC-1920 en la cuenta 5203 queda '
        'centralizado, sin repartir. La regla vale desde el mes que elijas; '
        'los meses cerrados no cambian.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('arranca sin montos fijos y con un pedazo del 100 % sin '
      'centro', (tester) async {
    // Act
    await _abrir(tester);

    // Assert: le falta el centro, así que «Guardar» se ve a 0.45.
    expect(find.byKey(const ValueKey('fijo-1-monto')), findsNothing);
    final porcentaje = tester.widget<TextField>(
      find.byKey(const ValueKey('A-porcentaje')),
    );
    expect(porcentaje.controller!.text, '100');
    expect(find.byKey(const ValueKey('B-porcentaje')), findsNothing);
    expect(_opacidadDe(tester, _guardar), 0.45);
  });

  testWidgets('guarda la primera versión con su genérico y su cuenta, y se '
      'cierra', (tester) async {
    // Arrange
    final cliente = await _abrir(tester);
    await _tocar(tester, find.byKey(const ValueKey('A-centro')));
    await _tocar(tester, find.text('CC-1600 · Tecnología').last);

    // Act
    await _tocar(tester, _guardar);

    // Assert: el mismo POST que una versión nueva (D79).
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', _rutaDeLasReglas));
    expect(enviado.cuerpo, {
      'generico': 'CC-1920',
      'cuenta': '5203',
      'mes_desde': mesAbiertoDemo,
      'fijos': <Object?>[],
      'pedazos': [
        {'porcentaje': '100', 'centro': 'CC-1600'},
      ],
    });
    expect(_guardar, findsNothing);
  });
}
