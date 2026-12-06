import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _seccion = 'AJUSTES DEL EJERCICIO';

Future<void> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  Map<String, Object?> cambios = const {},
}) async {
  await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {...ejemplosPresupuesto, ...cambios},
    empresa: empresa,
  );
  await tester.pumpAndSettle();
}

/// La anulación pendiente del traslado aprobado: el mismo traslado al revés.
Map<String, Object?> _anulacionDelTraslado() {
  final ajustes = ejemplosPresupuesto[rutaDeLosAjustes]! as List<Object?>;
  final traslado = ajustes.first! as Map<String, Object?>;
  return {
    ...traslado,
    'id': 'aj-4',
    'estado': 'PENDIENTE',
    'motivo': 'Se registró dos veces',
    'anula_id': 'aj-1',
    'aprobado_por': null,
    'aprobado_en': null,
  };
}

void main() {
  testWidgets('la lista muestra cada ajuste con su estado, su tipo, su motivo '
      'y quién lo registró', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: el aumento pendiente de los ejemplos.
    expect(find.text(_seccion), findsOneWidget);
    expect(find.text('PENDIENTE'), findsOneWidget);
    expect(
      find.text('Aumento · La tarifa de energía sube desde octubre'),
      findsOneWidget,
    );
    expect(
      find.text('Registró analista@ejemplo.edu el 12/10/2026'),
      findsOneWidget,
    );
  });

  testWidgets('un ajuste muestra cada movimiento con su línea, su mes y su '
      'monto', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: lo que baja va entre paréntesis, como en la tabla.
    expect(
      find.text('5201 · Energía eléctrica del edificio · Administración'),
      findsOneWidget,
    );
    expect(find.text('4,000.00'), findsOneWidget);
    expect(
      find.text('5202 · Vigilancia del edificio · Administración'),
      findsOneWidget,
    );
    expect(find.text('(2,000.00)'), findsOneWidget);
    expect(find.text('Octubre'), findsOneWidget);
    expect(find.text('Noviembre'), findsOneWidget);
    expect(find.text('Diciembre'), findsNWidgets(2));
  });

  testWidgets('un ajuste aprobado o rechazado dice quién lo revisó, y el '
      'rechazo su motivo', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: el segundo analista, por los cuatro ojos (D116).
    expect(find.text('Aprobó segundo.analista@ejemplo.edu'), findsOneWidget);
    expect(
      find.text(
        'Rechazó segundo.analista@ejemplo.edu: El contrato nuevo todavía no '
        'está firmado',
      ),
      findsOneWidget,
    );
  });

  testWidgets('una anulación dice qué ajuste anula', (tester) async {
    // Arrange y Act
    final ajustes = ejemplosPresupuesto[rutaDeLosAjustes]! as List<Object?>;
    await _montar(
      tester,
      cambios: {
        rutaDeLosAjustes: [ajustes.first, _anulacionDelTraslado()],
      },
    );

    // Assert: las dos quedan en la lista, ligadas (D115).
    expect(find.text('Anula el ajuste «$motivoDelTraslado»'), findsOneWidget);
  });

  testWidgets('sin ajustes muestra el vacío del ejercicio', (tester) async {
    // Arrange y Act
    await _montar(tester, cambios: {rutaDeLosAjustes: const <Object?>[]});

    // Assert
    expect(
      find.text('Todavía no hay ajustes en el ejercicio 2026'),
      findsOneWidget,
    );
  });

  testWidgets('un fallo al leer los ajustes muestra su mensaje y reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      cambios: {rutaDeLosAjustes: const ErrorDeApi(500, 'La API no responde')},
    );

    // Assert: las líneas se siguen viendo.
    expect(find.text('La API no responde'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('4101 · Ventas de contado'), findsOneWidget);
  });

  testWidgets('sin presupuesto.ajustar ni presupuesto.aprobar no pide la '
      'lista', (tester) async {
    // Arrange: pedirla daría su 403.
    final permisos = permisosDelAnalista.difference({
      'presupuesto.ajustar',
      'presupuesto.aprobar',
    });

    // Act
    await _montar(
      tester,
      empresa: empresaCon(permisos: permisos),
      cambios: {rutaDeLosAjustes: const ErrorDeApi(403, 'Sin permiso')},
    );

    // Assert
    expect(find.text(_seccion), findsNothing);
    expect(find.text('Sin permiso'), findsNothing);
  });
}
