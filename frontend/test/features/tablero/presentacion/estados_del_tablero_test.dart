import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/tablero/presentacion/estados_del_tablero.dart';

import '../../../core/widgets/montar.dart';

const _sinAprobar =
    'El presupuesto de 2026 no está aprobado: el tablero se ve desde que se '
    'aprueba';

void main() {
  testWidgets('el presupuesto sin aprobar muestra el mensaje de la API, sin '
      'reintentar (D108)', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      EstadoDeFallo(const ErrorDeApi(409, _sinAprobar), alReintentar: () {}),
    );

    // Assert
    expect(find.text('El tablero todavía no se ve'), findsOneWidget);
    expect(find.text(_sinAprobar), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('otro rechazo de la API muestra su mensaje y deja reintentar', (
    tester,
  ) async {
    // Arrange
    var reintentos = 0;
    await montar(
      tester,
      EstadoDeFallo(
        const ErrorDeApi(503, 'El servicio no responde'),
        alReintentar: () => reintentos++,
      ),
    );

    // Act
    await tester.tap(find.text('Reintentar'));

    // Assert
    expect(find.text('No se pudo cargar el tablero'), findsOneWidget);
    expect(find.text('El servicio no responde'), findsOneWidget);
    expect(reintentos, 1);
  });

  testWidgets('sin respuesta del servidor dice que el tablero solo lee', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      EstadoDeFallo(Exception('sin red'), alReintentar: () {}),
    );

    // Assert
    expect(find.textContaining('el tablero solo lee'), findsOneWidget);
  });

  testWidgets('el vacío sin áreas habla de las áreas del usuario', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const EstadoVacio(anio: 2026, area: null));

    // Assert
    expect(
      find.text('Tus áreas no tienen nada que comparar en 2026'),
      findsOneWidget,
    );
    expect(find.text('Ver el presupuesto'), findsOneWidget);
  });

  testWidgets('el vacío de un área dice su nombre', (tester) async {
    // Arrange y Act
    await montar(tester, const EstadoVacio(anio: 2026, area: 'Comercial'));

    // Assert
    expect(
      find.text('Comercial no tiene nada propio que comparar en 2026'),
      findsOneWidget,
    );
  });

  testWidgets('sin ejercicio del año dice que todavía no hay tablero', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const EstadoSinEjercicio());

    // Assert
    expect(find.text('Todavía no hay ejercicio de este año'), findsOneWidget);
  });
}
