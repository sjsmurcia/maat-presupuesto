import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/historial_del_real.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/ejercicios/2026/real';

Future<ClienteHttpFalso> _abrir(
  WidgetTester tester, {
  Object? historial = historialDeEjemplo,
  bool puedeVerlo = true,
}) async {
  final cliente = await montarPantalla(
    tester,
    HistorialDelReal(anio: 2026, puedeVerlo: puedeVerlo),
    respuestas: {_ruta: historial},
  );
  await tester.pumpAndSettle();
  return cliente;
}

/// La fecha como la ve quien mira, en su zona horaria: «02/10/2026».
String _fechaLocal(DateTime momento) {
  final local = momento.toLocal();
  String dos(int numero) => numero.toString().padLeft(2, '0');
  return '${dos(local.day)}/${dos(local.month)}/${local.year}';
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
    final subida = _fechaLocal(DateTime.utc(2026, 10, 2, 15));
    expect(find.text('analista@ejemplo.edu · $subida'), findsOneWidget);
    expect(find.text('1,281'), findsOneWidget);
  });

  testWidgets('sin real.cargar muestra que no tiene acceso y no pide el '
      'historial (D72)', (tester) async {
    // Act
    final cliente = await _abrir(tester, puedeVerlo: false);

    // Assert
    expect(find.text('Sin acceso al historial'), findsOneWidget);
    expect(cliente.leidas, isEmpty);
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

  testWidgets('un fallo sin mensaje de la API muestra el aviso, no el error '
      'crudo', (tester) async {
    // Act: una respuesta que no es una lista no trae mensaje
    await _abrir(tester, historial: 'no es una lista');

    // Assert
    expect(
      find.text('El servidor no respondió. Vuelve a intentarlo en un momento.'),
      findsOneWidget,
    );
  });
}
