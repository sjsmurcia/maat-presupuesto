import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/historial_del_real.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/ejercicios/2026/real';

Future<void> _abrir(
  WidgetTester tester, {
  Object? historial = historialDeEjemplo,
  bool puedeVerlo = true,
}) async {
  await montarPantalla(
    tester,
    HistorialDelReal(anio: 2026, puedeVerlo: puedeVerlo),
    respuestas: {_ruta: historial},
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra la carga vigente de cada mes y la reemplazada, con '
      'quién la subió y cuándo (D41)', (tester) async {
    // Act
    await _abrir(tester);

    // Assert
    expect(find.text('Septiembre 2026'), findsNWidgets(2));
    expect(find.text('VIGENTE'), findsNWidgets(3));
    expect(find.text('REEMPLAZADO'), findsOneWidget);
    expect(find.text('real-2026-09.xlsx'), findsOneWidget);
    expect(find.text('analista@ejemplo.edu · 02/10/2026'), findsOneWidget);
    expect(find.text('1,281'), findsOneWidget);
  });

  testWidgets('sin real.cargar muestra que no tiene acceso (D72)', (
    tester,
  ) async {
    // Act: sin respuesta, si lo pidiera saldría el 404 del falso
    await _abrir(tester, historial: null, puedeVerlo: false);

    // Assert
    expect(find.text('Sin acceso al historial'), findsOneWidget);
    expect(find.text('VIGENTE'), findsNothing);
  });

  testWidgets('sin cargas lo dice', (tester) async {
    // Act
    await _abrir(tester, historial: <Object?>[]);

    // Assert
    expect(find.text('Sin cargas'), findsOneWidget);
  });

  testWidgets('un rechazo de la API muestra su mensaje', (tester) async {
    // Arrange
    const rechazo = ErrorDeApi(
      403,
      'Te falta el permiso real.cargar en esta empresa',
    );

    // Act
    await _abrir(tester, historial: rechazo);

    // Assert
    expect(find.text(rechazo.mensaje), findsOneWidget);
  });
}
