import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _pendiente = '$rutaDeLosAjustes/aj-3';
const _aprobado = '$rutaDeLosAjustes/aj-1';

/// La pantalla con los ejemplos: el aumento aj-3 pendiente, el traslado
/// aj-1 aprobado y la rebaja aj-2 rechazada.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  Map<String, Object?> cambios = const {},
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {
      ...ejemplosPresupuesto,
      '$_pendiente/aprobar': null,
      '$_pendiente/rechazar': null,
      '$_aprobado/anular': null,
      ...cambios,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

/// La lista va debajo de las líneas: primero se lleva a la vista.
Future<void> _tocar(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

double _opacidadDe(WidgetTester tester, String texto) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(texto), matching: find.byType(Opacity)).first,
    )
    .opacity;

void main() {
  testWidgets('aprobar un ajuste pendiente pide confirmarlo y lo envía', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Aprobar'));

    // Act
    await _tocar(tester, find.text('Aprobar el ajuste'));

    // Assert
    expect(cliente.enviados, [
      (metodo: 'POST', ruta: '$_pendiente/aprobar', cuerpo: null),
    ]);
  });

  testWidgets('cancelar la confirmación de aprobar no envía nada', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Aprobar'));

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(cliente.enviados, isEmpty);
  });

  testWidgets('rechazar un ajuste pendiente pide su motivo y lo envía', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Rechazar'));
    await tester.enterText(find.byType(TextField), 'Falta la cotización');
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Rechazar el ajuste').last);

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_pendiente/rechazar');
    expect(enviado.cuerpo, {'motivo': 'Falta la cotización'});
  });

  testWidgets('anular un ajuste aprobado pide su motivo y lo envía', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text('Anular'));
    await tester.enterText(find.byType(TextField), 'Se registró dos veces');
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Anular el ajuste').last);

    // Assert: queda pendiente, como cualquier ajuste (D115).
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_aprobado/anular');
    expect(enviado.cuerpo, {'motivo': 'Se registró dos veces'});
  });

  testWidgets('un rechazo de la API se ve con su mensaje', (tester) async {
    // Arrange: los cuatro ojos los decide la API (D116).
    const mensaje = 'Quien registró el ajuste no lo puede aprobar ni rechazar';
    await _montar(
      tester,
      cambios: {'$_pendiente/aprobar': const ErrorDeApi(403, mensaje)},
    );
    await _tocar(tester, find.text('Aprobar'));

    // Act
    await _tocar(tester, find.text('Aprobar el ajuste'));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
  });

  testWidgets('sin presupuesto.aprobar, «Aprobar» y «Rechazar» se ven a 0.45 '
      'y no abren nada', (tester) async {
    // Arrange
    final permisos = permisosDelAnalista.difference({'presupuesto.aprobar'});
    await _montar(tester, empresa: empresaCon(permisos: permisos));

    // Act
    await _tocar(tester, find.text('Aprobar'));

    // Assert: se ven, atenuados, en vez de esconderse (D52).
    expect(_opacidadDe(tester, 'Aprobar'), 0.45);
    expect(_opacidadDe(tester, 'Rechazar'), 0.45);
    expect(find.text('Aprobar el ajuste'), findsNothing);
  });

  testWidgets('sin presupuesto.ajustar, «Anular» se ve a 0.45 y no abre nada', (
    tester,
  ) async {
    // Arrange
    final permisos = permisosDelAnalista.difference({'presupuesto.ajustar'});
    await _montar(tester, empresa: empresaCon(permisos: permisos));

    // Act
    await _tocar(tester, find.text('Anular'));

    // Assert
    expect(_opacidadDe(tester, 'Anular'), 0.45);
    expect(find.text('Anular el ajuste'), findsNothing);
  });

  testWidgets('cada estado ofrece lo suyo: el pendiente se revisa, el aprobado '
      'se anula y el rechazado no tiene nada', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: un ajuste de cada estado en los ejemplos.
    expect(find.text('Aprobar'), findsOneWidget);
    expect(find.text('Rechazar'), findsOneWidget);
    expect(find.text('Anular'), findsOneWidget);
  });
}
