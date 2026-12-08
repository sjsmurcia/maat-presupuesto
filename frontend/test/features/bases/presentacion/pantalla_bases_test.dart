import 'package:flutter/material.dart';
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

  testWidgets('con solo tablero.ver no ofrece crear ni cargar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, permisos: {'tablero.ver'});

    // Assert
    expect(find.text('Nueva base'), findsNothing);
    expect(find.text('Nueva versión'), findsNothing);
  });

  testWidgets('Nueva base manda el nombre escrito, sin espacios de más', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await tester.tap(find.text('Nueva base'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' Horas de soporte ');
    await tester.pump();

    // Act
    await tester.tap(find.text('Crear la base'));
    await tester.pumpAndSettle();

    // Assert
    final envio = cliente.enviados.single;
    expect((envio.metodo, envio.ruta), ('POST', rutaDeLasBases));
    expect(envio.cuerpo, {'nombre': 'Horas de soporte'});
    expect(find.text('Crear la base'), findsNothing);
  });

  testWidgets('Nueva base rechazada muestra el mensaje de la API', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'Ya hay una base «Metros cuadrados» en esta empresa';
    await _montar(
      tester,
      otras: {
        rutaDeLasBases: (Object? cuerpo) =>
            cuerpo == null ? [baseDeMetros] : const ErrorDeApi(409, mensaje),
      },
    );
    await tester.tap(find.text('Nueva base'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Metros cuadrados');
    await tester.pump();

    // Act
    await tester.tap(find.text('Crear la base'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text(mensaje), findsOneWidget);
  });

  testWidgets('Nueva versión parte de la vigente y manda el mes abierto', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await tester.tap(find.text('Nueva versión'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('CC-1600')), '60');
    await tester.pump();

    // Act
    await tester.tap(find.text('Guardar la versión'));
    await tester.pumpAndSettle();

    // Assert
    final envio = cliente.enviados.single;
    expect((envio.metodo, envio.ruta), ('POST', rutaDeLasVigencias));
    expect(envio.cuerpo, {
      'mes_desde': 10,
      'valores': [
        {'destino': 'CC-1000', 'valor': '120.5'},
        {'destino': 'CC-1100', 'valor': '0'},
        {'destino': 'CC-1600', 'valor': '60'},
      ],
    });
  });

  testWidgets('Nueva versión rechazada muestra el mensaje de la API', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'Los valores de la base no pueden ser todos cero';
    await _montar(
      tester,
      otras: {rutaDeLasVigencias: const ErrorDeApi(422, mensaje)},
    );
    await tester.tap(find.text('Nueva versión'));
    await tester.pumpAndSettle();

    // Act
    await tester.tap(find.text('Guardar la versión'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text(mensaje), findsOneWidget);
  });
}
