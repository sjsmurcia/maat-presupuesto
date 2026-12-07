import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/pantalla_reglas.dart';

import '../../../core/montar_pantalla.dart';

const _rutaDeLasReglas = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/reglas';
const _rutaDeLasBases = '/empresas/$idEmpresaDemo/bases';

Future<void> _abrir(
  WidgetTester tester, {
  Map<String, Object?> respuestas = ejemplosReglas,
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  await montarPantalla(
    tester,
    const PantallaReglas(),
    respuestas: respuestas,
    empresa: empresa,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la lista muestra cada genérico con sus gastos y sus vigentes', (
    tester,
  ) async {
    // Act
    await _abrir(tester);

    // Assert: 5201 tiene dos vigentes, una desde enero y otra desde octubre.
    expect(find.text('CC-1910'), findsOneWidget);
    expect(find.text('CC-1920'), findsOneWidget);
    expect(find.text('desde ene, oct'), findsOneWidget);
    expect(find.text('desde ene'), findsNWidgets(2));
  });

  testWidgets('al abrir, el detalle muestra la vigente más nueva del primero', (
    tester,
  ) async {
    // Act
    await _abrir(tester);

    // Assert
    expect(find.text('Regla del gasto 5201 en CC-1910'), findsOneWidget);
    expect(find.text('desde octubre'), findsOneWidget);
    expect(
      find.text(
        'se reparte por la base «Metros cuadrados», solo entre CC-1000 y '
        'CC-1600',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Sin montos fijos: todo el gasto va a los pedazos.'),
      findsOneWidget,
    );
  });

  testWidgets('al elegir un gasto se ven sus fijos y sus pedazos exactos', (
    tester,
  ) async {
    // Arrange
    await _abrir(tester);

    // Act
    await tester.tap(find.text('5203'));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text('CC-1990'), findsOneWidget);
    expect(find.text('15,000.00'), findsOneWidget);
    expect(find.text('40 %'), findsOneWidget);
    expect(find.text('va entero a CC-1000'), findsOneWidget);
    expect(find.text('60 %'), findsOneWidget);
    expect(
      find.text('se reparte por toda la base «Metros cuadrados»'),
      findsOneWidget,
    );
    expect(
      find.text('Creada por analista@ejemplo.test el 20 ene 2026'),
      findsOneWidget,
    );
  });

  testWidgets('una versión reemplazada se ve con su chip y su aviso', (
    tester,
  ) async {
    // Arrange
    await _abrir(tester);
    await tester.tap(find.text('5203'));
    await tester.pumpAndSettle();

    // Act
    await tester.tap(find.text('REEMPLAZADA'));
    await tester.pumpAndSettle();

    // Assert: la anterior se sigue consultando (D79).
    expect(find.text('12,000.00'), findsOneWidget);
    expect(find.text('50 %'), findsNWidgets(2));
    expect(
      find.text(
        'Esta versión quedó reemplazada el 20 ene 2026 por otra del mismo '
        'mes: ya no reparte y se guarda para consultarla.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sin reglas muestra el estado vacío', (tester) async {
    // Act
    await _abrir(
      tester,
      respuestas: {_rutaDeLasReglas: <Object?>[], _rutaDeLasBases: <Object?>[]},
    );

    // Assert
    expect(find.text('Todavía no hay reglas en 2026'), findsOneWidget);
  });

  testWidgets('un responsable sin reglas lee que no hay para sus áreas', (
    tester,
  ) async {
    // Act: la API solo le manda las reglas que reparten a sus áreas (D87).
    await _abrir(
      tester,
      respuestas: {_rutaDeLasReglas: <Object?>[], _rutaDeLasBases: <Object?>[]},
      empresa: const EmpresaElegida(
        id: idEmpresaDemo,
        nombre: 'Empresa Demo',
        rol: 'Responsable de área',
        permisos: {'tablero.ver'},
        areas: ['area-ventas'],
        ejercicioActual: anioDemo,
        mesAbierto: mesAbiertoDemo,
        estadoPresupuesto: 'BORRADOR',
      ),
    );

    // Assert
    expect(
      find.text('No hay reglas que repartan a tus áreas en 2026'),
      findsOneWidget,
    );
    expect(find.text('Todavía no hay reglas en 2026'), findsNothing);
  });

  testWidgets('un error de la API se muestra con su mensaje tal cual', (
    tester,
  ) async {
    // Arrange
    const mensaje =
        'Te falta el permiso reglas.editar o tablero.ver en esta empresa';

    // Act
    await _abrir(
      tester,
      respuestas: {_rutaDeLasReglas: const ErrorDeApi(403, mensaje)},
    );

    // Assert
    expect(find.text('No se pudieron cargar las reglas'), findsOneWidget);
    expect(find.text(mensaje), findsOneWidget);
  });

  testWidgets('sin ejercicio dice que todavía no hay ejercicio', (
    tester,
  ) async {
    // Act
    await _abrir(
      tester,
      empresa: const EmpresaElegida(
        id: idEmpresaDemo,
        nombre: 'Empresa Demo',
        rol: 'Analista de presupuesto',
        permisos: permisosDelAnalista,
        areas: null,
        ejercicioActual: null,
        mesAbierto: null,
        estadoPresupuesto: null,
      ),
    );

    // Assert
    expect(find.text('Todavía no hay ejercicio'), findsOneWidget);
  });
}
