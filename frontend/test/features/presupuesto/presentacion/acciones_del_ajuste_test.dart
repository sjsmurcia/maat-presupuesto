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

  testWidgets('sin presupuesto.aprobar, «Aprobar» se ve a 0.45 y no abre '
      'nada', (tester) async {
    // Arrange
    final permisos = permisosDelAnalista.difference({'presupuesto.aprobar'});
    await _montar(tester, empresa: empresaCon(permisos: permisos));

    // Act
    await _tocar(tester, find.text('Aprobar'));

    // Assert: se ven, atenuados, en vez de esconderse (D52).
    expect(_opacidadDe(tester, 'Aprobar'), 0.45);
    expect(find.text('Aprobar el ajuste'), findsNothing);
  });

  testWidgets('solo el ajuste pendiente ofrece «Aprobar»', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: un ajuste de cada estado en los ejemplos.
    expect(find.text('Aprobar'), findsOneWidget);
  });
}
