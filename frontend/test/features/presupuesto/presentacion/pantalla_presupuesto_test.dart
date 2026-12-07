import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/lineas_del_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

Future<void> _montar(
  WidgetTester tester, {
  Map<String, Object?> cambios = const {},
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {...ejemplosPresupuesto, ...cambios},
    empresa: empresa,
  );
  await tester.pumpAndSettle();
}

/// Lo que se busca en la cabecera o en la tabla: la lista de los ajustes,
/// debajo, también muestra estados, motivos y montos.
Finder _enLaCabecera(Finder finder) =>
    find.descendant(of: find.byType(MaatCabecera), matching: finder);

Finder _enLaTabla(Finder finder) =>
    find.descendant(of: find.byType(LineasDelPresupuesto), matching: finder);

void main() {
  testWidgets('con líneas muestra el ejercicio, su estado y sus cifras', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert: las cifras llegan sumadas de la API.
    expect(find.text('Presupuesto 2026'), findsOneWidget);
    expect(_enLaCabecera(find.text('APROBADO')), findsOneWidget);
    expect(find.text('L 16,466,000.00'), findsOneWidget);
    expect(find.text('L 2,352,000.00'), findsOneWidget);
    expect(find.text('4 áreas'), findsOneWidget);
  });

  testWidgets(
    'una línea sin ajustes muestra su original con su responsable y su total',
    (tester) async {
      // Arrange y Act
      await _montar(tester);

      // Assert: el responsable sale por su nombre, del catálogo de áreas.
      expect(find.text('4101 · Ventas de contado'), findsOneWidget);
      expect(find.text('5,400,000.00'), findsOneWidget);
      expect(find.text('Ventas'), findsNWidgets(2));
    },
  );

  testWidgets('la tabla nombra sus meses con sus tres primeras letras', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    const meses = 'ENE FEB MAR ABR MAY JUN JUL AGO SEP OCT NOV DIC';
    for (final mes in meses.split(' ')) {
      expect(find.text(mes), findsOneWidget);
    }
  });

  testWidgets(
    'una línea con un traslado aprobado muestra el ajuste con su motivo y '
    'el vigente',
    (tester) async {
      // Arrange y Act
      await _montar(tester);

      // Assert: baja diciembre de los sueldos de Tecnología y sube el de la
      // nube; la fila de la línea sigue con el original (D118).
      expect(
        _enLaTabla(find.text('Traslado · $motivoDelTraslado')),
        findsNWidgets(2),
      );
      expect(find.text('Vigente'), findsNWidgets(2));
      expect(_enLaTabla(find.text('(10,000.00)')), findsNWidgets(2));
      expect(find.text('210,000.00'), findsOneWidget);
      expect(find.text('1,530,000.00'), findsOneWidget);
      expect(find.text('550,000.00'), findsOneWidget);
    },
  );

  testWidgets('un ejercicio sin líneas muestra el vacío con su estado', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      cambios: {
        rutaDeLaVista: vistaCon(estado: 'BORRADOR', lineas: [], cuentas: []),
      },
    );

    // Assert
    expect(
      find.text('El ejercicio 2026 todavía no tiene líneas de detalle'),
      findsOneWidget,
    );
    expect(find.text('BORRADOR'), findsOneWidget);
  });

  testWidgets('sin ejercicio actual lo dice sin pedir la vista', (
    tester,
  ) async {
    // Arrange y Act: sin respuestas, pedir la vista sería un 404.
    await _montar(
      tester,
      empresa: const EmpresaElegida(
        id: 'emp-demo',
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
    expect(find.text('Todavía no hay ejercicio de este año'), findsOneWidget);
  });

  testWidgets('un fallo de carga muestra el mensaje de la API y reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      cambios: {
        rutaDeLaVista: const ErrorDeApi(404, 'No existe el ejercicio 2026'),
      },
    );

    // Assert
    expect(find.text('No existe el ejercicio 2026'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('un fallo al leer las áreas muestra su mensaje y reintentar', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      cambios: {
        rutaDeLasAreas: const ErrorDeApi(404, 'No existe la empresa emp-demo'),
      },
    );

    // Assert
    expect(find.text('No existe la empresa emp-demo'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets(
    'un fallo de carga se ve enseguida, sin reintentos que lo demoren',
    (
      tester,
    ) async {
      // Arrange
      await montarPantalla(
        tester,
        const PantallaPresupuesto(),
        respuestas: {
          ...ejemplosPresupuesto,
          rutaDeLaVista: const ErrorDeApi(404, 'No existe el ejercicio 2026'),
        },
      );

      // Act: un solo cuadro, sin adelantar el reloj.
      await tester.pump();

      // Assert
      expect(find.text('No existe el ejercicio 2026'), findsOneWidget);
    },
  );

  testWidgets('sin presupuesto.ver muestra que no tiene acceso', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(tester, empresa: empresaCon(permisos: {'tablero.ver'}));

    // Assert
    expect(find.text('No tienes acceso al presupuesto'), findsOneWidget);
  });
}
