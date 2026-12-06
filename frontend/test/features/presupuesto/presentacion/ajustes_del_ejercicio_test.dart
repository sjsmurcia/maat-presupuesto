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
