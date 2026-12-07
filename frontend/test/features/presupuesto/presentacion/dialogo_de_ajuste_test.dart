import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/dialogo_de_ajuste.dart';

import '../respuestas_de_prueba.dart';

const _sueldos = '5101 · Sueldos y salarios · Tecnología';
const _nube = '5204 · Nube y correo compartidos · Tecnología';
const _registrar = 'Registrar el ajuste';
const _motivo = 'La nube crece en diciembre';

const DatosDelAjuste _datos = (
  ejercicio: (empresaId: 'emp-demo', anio: 2026),
  estado: 'APROBADO',
  lineas: {'lin-4': _sueldos, 'lin-8': _nube},
  mesAbierto: 10,
);

/// Abre el diálogo desde un botón, con el tema de Maat y el [cliente].
/// Devuelve lo que el diálogo da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester,
  ClienteHttpFalso cliente,
) async {
  tester.view
    ..physicalSize = const Size(1440, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late Future<bool> resultado;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [clienteHttpProvider.overrideWithValue(cliente)],
      child: MaterialApp(
        theme: temaMaat(TokensMaat.claro, Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  resultado = registrarAjusteConDialogo(context, _datos),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return resultado;
}

/// La lista que muestra [texto]. Se toca la lista y no su texto, porque
/// una pista no recibe el toque.
Finder _listaCon(Finder texto) => find.ancestor(
  of: texto,
  matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
);

Future<void> _elegir(WidgetTester tester, Finder lista, String opcion) async {
  await tester.tap(_listaCon(lista));
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

/// De los sueldos de octubre a la nube de diciembre, con su monto y motivo.
Future<void> _llenarTraslado(
  WidgetTester tester, {
  String motivo = _motivo,
}) async {
  await _elegir(tester, find.text('Elige una línea').first, _sueldos);
  await _elegir(tester, find.text('Elige una línea'), _nube);
  await _elegir(tester, find.text('Octubre').last, 'Diciembre');
  await tester.enterText(find.byType(TextField).first, '18,500.00');
  await tester.enterText(find.byType(TextField).last, motivo);
  await tester.pump();
}

double _opacidadDe(WidgetTester tester, String texto) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(texto), matching: find.byType(Opacity)).first,
    )
    .opacity;

/// El falso con el registro en camino hasta que el test complete [_enCamino].
class _ConElRegistroEnCamino extends ClienteHttpFalso {
  _ConElRegistroEnCamino(super._respuestas, this._enCamino);

  final Completer<void> _enCamino;

  @override
  Future<Object?> enviar(String ruta, {Object? cuerpo}) async {
    final respuesta = await super.enviar(ruta, cuerpo: cuerpo);
    await _enCamino.future;
    return respuesta;
  }
}

void main() {
  testWidgets('abierto muestra su ejercicio y los dos lados del traslado, en '
      'el mes abierto', (tester) async {
    // Arrange y Act
    await _abrir(tester, ClienteHttpFalso({}));

    // Assert
    expect(find.text('Ajuste presupuestario'), findsOneWidget);
    expect(find.text('Ejercicio 2026 · APROBADO'), findsOneWidget);
    expect(find.text('DESDE LA LÍNEA'), findsOneWidget);
    expect(find.text('HACIA LA LÍNEA'), findsOneWidget);
    expect(find.text('Octubre'), findsNWidgets(2));
    expect(find.text(_registrar), findsOneWidget);
  });

  testWidgets('registrar un traslado envía sus dos movimientos y cierra el '
      'diálogo con true', (tester) async {
    // Arrange
    final cliente = ClienteHttpFalso({rutaDeLosAjustes: const <Object?>[]});
    final resultado = await _abrir(tester, cliente);
    await _llenarTraslado(tester);

    // Act
    await tester.tap(find.text(_registrar));
    await tester.pumpAndSettle();

    // Assert: queda pendiente; el vigente cambia cuando lo aprueben (D116).
    expect(cliente.enviados.single.cuerpo, {
      'tipo': 'TRASLADO',
      'motivo': _motivo,
      'movimientos': [
        {'linea_id': 'lin-4', 'mes': 10, 'monto': '-18500'},
        {'linea_id': 'lin-8', 'mes': 12, 'monto': '18500'},
      ],
    });
    expect(find.text('Ajuste presupuestario'), findsNothing);
    expect(await resultado, isTrue);
  });

  for (final (tipo, queda, sale) in [
    ('Aumento', 'HACIA LA LÍNEA', 'DESDE LA LÍNEA'),
    ('Rebaja', 'DESDE LA LÍNEA', 'HACIA LA LÍNEA'),
  ]) {
    testWidgets('elegir $tipo deja solo su lado', (tester) async {
      // Arrange
      await _abrir(tester, ClienteHttpFalso({}));

      // Act
      await tester.tap(find.text(tipo));
      await tester.pumpAndSettle();

      // Assert: el aumento solo recibe y la rebaja solo da (D117).
      expect(find.text(queda), findsOneWidget);
      expect(find.text(sale), findsNothing);
    });
  }

  testWidgets('un rechazo de la API muestra su mensaje y deja el diálogo '
      'abierto', (tester) async {
    // Arrange
    const mensaje = 'La línea 5101 quedaría en negativo en el mes 10';
    final cliente = ClienteHttpFalso({
      rutaDeLosAjustes: const ErrorDeApi(422, mensaje),
    });
    await _abrir(tester, cliente);
    await _llenarTraslado(tester);

    // Act
    await tester.tap(find.text(_registrar));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(find.text('Ajuste presupuestario'), findsOneWidget);
  });

  testWidgets('sin el motivo, «Registrar el ajuste» se ve a 0.45 y no envía '
      'nada', (tester) async {
    // Arrange
    final cliente = ClienteHttpFalso({rutaDeLosAjustes: const <Object?>[]});
    await _abrir(tester, cliente);
    await _llenarTraslado(tester, motivo: '');

    // Act
    await tester.tap(find.text(_registrar));
    await tester.pumpAndSettle();

    // Assert
    expect(_opacidadDe(tester, _registrar), 0.45);
    expect(cliente.enviados, isEmpty);
  });

  testWidgets('mientras va en camino, «Registrar el ajuste» se ve a 0.45 y no '
      'envía otro', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    final cliente = _ConElRegistroEnCamino({
      rutaDeLosAjustes: const <Object?>[],
    }, enCamino);
    await _abrir(tester, cliente);
    await _llenarTraslado(tester);
    await tester.tap(find.text(_registrar));
    await tester.pump();

    // Act
    await tester.tap(find.text(_registrar));
    await tester.pump();

    // Assert
    expect(_opacidadDe(tester, _registrar), 0.45);
    expect(cliente.enviados, hasLength(1));
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cancelar cierra el diálogo con false y no envía nada', (
    tester,
  ) async {
    // Arrange
    final cliente = ClienteHttpFalso({});
    final resultado = await _abrir(tester, cliente);

    // Act
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('Ajuste presupuestario'), findsNothing);
    expect(await resultado, isFalse);
    expect(cliente.enviados, isEmpty);
  });
}
