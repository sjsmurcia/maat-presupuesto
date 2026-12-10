import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/reportes/presentacion/estados_de_los_reportes.dart';

import '../../../core/widgets/montar.dart';

const _sinAprobar =
    'El presupuesto de 2026 no está aprobado: los reportes se ven desde que '
    'se aprueba';

void main() {
  testWidgets('el presupuesto sin aprobar muestra el mensaje de la API, sin '
      'reintentar (D108)', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      EstadoDeFallo(const ErrorDeApi(409, _sinAprobar), alReintentar: () {}),
    );

    // Assert
    expect(find.text('Los reportes todavía no se ven'), findsOneWidget);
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
    expect(find.text('No se pudo cargar el reporte'), findsOneWidget);
    expect(find.text('El servicio no responde'), findsOneWidget);
    expect(reintentos, 1);
  });

  testWidgets('sin respuesta del servidor dice que los reportes solo leen', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      EstadoDeFallo(Exception('sin red'), alReintentar: () {}),
    );

    // Assert
    expect(find.textContaining('los reportes solo leen'), findsOneWidget);
  });

  testWidgets('sin nada que comparar lo dice con el año y lleva al '
      'presupuesto', (tester) async {
    // Arrange y Act
    await montar(tester, const EstadoVacio(anio: 2026));

    // Assert
    expect(
      find.text('Tus áreas no tienen nada que comparar en 2026'),
      findsOneWidget,
    );
    expect(find.text('Ver el presupuesto'), findsOneWidget);
  });

  testWidgets('sin permiso dice cuál le falta (D136)', (tester) async {
    // Arrange y Act
    await montar(tester, const EstadoSinPermiso());

    // Assert
    expect(find.text('No tienes acceso a los reportes'), findsOneWidget);
    expect(
      find.text('Ver los reportes pide el permiso reportes.ver.'),
      findsOneWidget,
    );
  });

  testWidgets('sin ejercicio dice que los reportes se ven desde que se '
      'aprueba', (tester) async {
    // Arrange y Act
    await montar(tester, const EstadoSinEjercicio());

    // Assert
    expect(find.text('Todavía no hay ejercicio de este año'), findsOneWidget);
  });
}
