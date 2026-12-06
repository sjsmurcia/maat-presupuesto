import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/pantalla_tablero.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas.dart';

const _sinAprobar =
    'El presupuesto de 2026 no está aprobado: el tablero se ve desde que se '
    'aprueba';

Future<ClienteHttpFalso> _abrir(
  WidgetTester tester,
  Map<String, Object?> respuestas, {
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaTablero(),
    respuestas: respuestas,
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

void main() {
  testWidgets('el tablero abre en el mes abierto con la primera área', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, ejemplosTablero);

    // Assert
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
    expect(find.text('5204 Servicios en la nube'), findsOneWidget);
    expect(find.text('Total de gastos'), findsOneWidget);
    expect(find.textContaining('Octubre está abierto'), findsOneWidget);
  });

  testWidgets('sin tablero.ver muestra que no tiene acceso y no pide el '
      'tablero (D52)', (tester) async {
    // Arrange
    final sinPermiso = empresaCon(permisos: {'presupuesto.ver'});

    // Act
    final cliente = await _abrir(tester, ejemplosTablero, empresa: sinPermiso);

    // Assert
    expect(find.text('No tienes acceso al tablero'), findsOneWidget);
    expect(cliente.leidas, isEmpty);
  });

  testWidgets('sin el presupuesto aprobado muestra el mensaje de la API '
      '(D108)', (tester) async {
    // Arrange y Act
    await _abrir(tester, {
      rutaDelMes(10): const ErrorDeApi(409, _sinAprobar),
    });

    // Assert
    expect(find.text(_sinAprobar), findsOneWidget);
  });

  testWidgets('sin áreas que comparar muestra el vacío', (tester) async {
    // Arrange y Act
    await _abrir(tester, {rutaDelMes(10): tablero(10, [])});

    // Assert
    expect(
      find.text('Tus áreas no tienen nada que comparar en 2026'),
      findsOneWidget,
    );
  });

  testWidgets('un área sin nada propio muestra el vacío con su nombre', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, {
      rutaDelMes(10): tablero(10, [area('com', 'Comercial')]),
    });

    // Assert
    expect(
      find.text('Comercial no tiene nada propio que comparar en 2026'),
      findsOneWidget,
    );
  });
}
