import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/editor_de_version.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/eleccion_del_gasto.dart';

import '../../../core/montar_pantalla.dart';

const _rutaDeLosCentros = '/empresas/$idEmpresaDemo/centros';
const _rutaDeLasCuentas = '/empresas/$idEmpresaDemo/cuentas';
final Finder _seguir = find.text('Seguir');

/// Los gastos de los ejemplos que ya tienen regla.
const Set<GastoDeLaRegla> _conRegla = {
  (generico: 'CC-1910', cuenta: '5201'),
  (generico: 'CC-1910', cuenta: '5203'),
  (generico: 'CC-1920', cuenta: '5204'),
};

/// Abre la elección y anota lo que devuelve al cerrarse.
class _AbreLaEleccion extends StatelessWidget {
  const _AbreLaEleccion(this.alResponder);

  final ValueChanged<GastoDeLaRegla?> alResponder;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => unawaited(_elegir(context)),
      child: const Text('Abrir'),
    );
  }

  Future<void> _elegir(BuildContext context) async {
    alResponder(
      await elegirElGastoConDialogo(
        context,
        empresaId: idEmpresaDemo,
        conRegla: _conRegla,
      ),
    );
  }
}

/// Abre la elección y da la lista de lo que devolvió, vacía mientras sigue
/// abierta.
Future<List<GastoDeLaRegla?>> _abrir(
  WidgetTester tester, {
  Map<String, Object?> respuestas = const {},
}) async {
  final respuestasDadas = <GastoDeLaRegla?>[];
  await montarPantalla(
    tester,
    _AbreLaEleccion(respuestasDadas.add),
    respuestas: {...ejemplosReglas, ...ejemplosCuentas, ...respuestas},
  );
  await _tocar(tester, find.text('Abrir'));
  return respuestasDadas;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _elegir(WidgetTester tester, String lista, String opcion) async {
  await _tocar(tester, find.byKey(ValueKey(lista)));
  await _tocar(tester, find.text(opcion).last);
}

double _opacidadDe(WidgetTester tester, Finder boton) => tester
    .widget<Opacity>(find.ancestor(of: boton, matching: find.byType(Opacity)))
    .opacity;

void main() {
  testWidgets('ofrece los genéricos activos con su nombre', (tester) async {
    // Arrange
    await _abrir(tester);

    // Act
    await _tocar(tester, find.byKey(const ValueKey('generico')));

    // Assert: un específico no tiene regla (D12).
    expect(find.text('CC-1910 · Servicios Generales'), findsWidgets);
    expect(find.text('CC-1920 · Nube compartida'), findsWidgets);
    expect(find.text('CC-1000 · Administración'), findsNothing);
  });

  testWidgets('de un genérico ofrece las cuentas que se reparten y que '
      'todavía no tienen regla', (tester) async {
    // Arrange
    await _abrir(tester);
    await _elegir(tester, 'generico', 'CC-1910 · Servicios Generales');

    // Act
    await _tocar(tester, find.byKey(const ValueKey('cuenta')));

    // Assert: 5201 y 5203 ya tienen regla en CC-1910 (D42); un ingreso no
    // se reparte (D85).
    expect(find.text('5202 · Vigilancia'), findsWidgets);
    expect(find.text('6101 · Costo de ventas'), findsWidgets);
    expect(find.text('5201 · Energía eléctrica'), findsNothing);
    expect(find.text('5203 · Alquiler'), findsNothing);
    expect(find.text('4101 · Ventas de contado'), findsNothing);
  });

  testWidgets('da el genérico y la cuenta que se eligen', (tester) async {
    // Arrange
    final respuestas = await _abrir(tester);
    await _elegir(tester, 'generico', 'CC-1920 · Nube compartida');
    await _elegir(tester, 'cuenta', '5203 · Alquiler');

    // Act
    await _tocar(tester, _seguir);

    // Assert
    expect(respuestas, [(generico: 'CC-1920', cuenta: '5203')]);
    expect(_seguir, findsNothing);
  });

  testWidgets('con solo el genérico, «Seguir» se ve a 0.45 y no cierra', (
    tester,
  ) async {
    // Arrange
    final respuestas = await _abrir(tester);
    await _elegir(tester, 'generico', 'CC-1920 · Nube compartida');

    // Act
    await _tocar(tester, _seguir);

    // Assert
    expect(_opacidadDe(tester, _seguir), 0.45);
    expect(respuestas, isEmpty);
  });

  testWidgets('al cambiar a un genérico donde la cuenta ya tiene regla, la '
      'cuenta se borra', (tester) async {
    // Arrange
    await _abrir(tester);
    await _elegir(tester, 'generico', 'CC-1920 · Nube compartida');
    await _elegir(tester, 'cuenta', '5203 · Alquiler');

    // Act
    await _elegir(tester, 'generico', 'CC-1910 · Servicios Generales');

    // Assert
    expect(find.text('5203 · Alquiler'), findsNothing);
    expect(_opacidadDe(tester, _seguir), 0.45);
  });

  testWidgets('sin genéricos activos lo dice y no deja seguir', (
    tester,
  ) async {
    // Act
    await _abrir(
      tester,
      respuestas: {_rutaDeLosCentros: <Object?>[]},
    );

    // Assert
    expect(
      find.text(
        'La empresa no tiene genéricos activos: un gasto compartido se '
        'reparte desde su genérico. Créalo primero en Centros.',
      ),
      findsOneWidget,
    );
    expect(_opacidadDe(tester, _seguir), 0.45);
  });

  testWidgets('un error de la API se muestra con su mensaje tal cual', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'No existe la empresa $idEmpresaDemo';

    // Act
    await _abrir(
      tester,
      respuestas: {_rutaDeLasCuentas: const ErrorDeApi(404, mensaje)},
    );

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(_opacidadDe(tester, _seguir), 0.45);
  });
}
