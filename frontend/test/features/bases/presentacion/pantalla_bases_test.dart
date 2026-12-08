import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/bases/presentacion/pantalla_bases.dart';

import '../../../core/montar_pantalla.dart';
import '../ejemplos_de_prueba.dart';

Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  Set<String> permisos = permisosDelAnalista,
  Map<String, Object?> otras = const {},
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaBases(),
    empresa: empresaCon(permisos: permisos),
    respuestas: {...respuestasDePrueba, ...otras},
  );
  await tester.pumpAndSettle();
  return cliente;
}

void main() {
  testWidgets('con bases muestra cada versión con sus valores y su estado', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    expect(find.text('Metros cuadrados'), findsOneWidget);
    expect(find.text('Desde enero'), findsNWidgets(2));
    expect(find.text('VIGENTE'), findsOneWidget);
    expect(find.text('REEMPLAZADA'), findsOneWidget);
    expect(find.text('120.5'), findsOneWidget);
    expect(find.text('99'), findsOneWidget);
  });

  testWidgets('sin bases dice que todavía no hay', (tester) async {
    // Arrange y Act
    await _montar(tester, otras: {rutaDeLasBases: <Object?>[]});

    // Assert
    expect(find.text('Todavía no hay bases'), findsOneWidget);
  });

  testWidgets('cuando la API falla muestra su mensaje tal cual', (
    tester,
  ) async {
    // Arrange
    const rechazo = ErrorDeApi(404, 'No existe el ejercicio 2026');

    // Act
    await _montar(tester, otras: {rutaDeLasBases: rechazo});

    // Assert
    expect(find.text('No se pudieron cargar las bases'), findsOneWidget);
    expect(find.text('No existe el ejercicio 2026'), findsOneWidget);
  });

  testWidgets('sin reglas.editar ni tablero.ver dice qué permiso falta', (
    tester,
  ) async {
    // Arrange y Act
    final cliente = await _montar(tester, permisos: {'presupuesto.ver'});

    // Assert
    expect(find.text('No tienes acceso a las bases'), findsOneWidget);
    expect(cliente.leidas, isNot(contains(rutaDeLasBases)));
  });

  testWidgets('con solo tablero.ver también ve la lista', (tester) async {
    // Arrange y Act
    await _montar(tester, permisos: {'tablero.ver'});

    // Assert
    expect(find.text('Metros cuadrados'), findsOneWidget);
  });
}
