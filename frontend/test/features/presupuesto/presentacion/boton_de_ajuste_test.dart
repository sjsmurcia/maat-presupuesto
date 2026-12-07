import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _boton = 'Ajuste presupuestario';
const _dialogo = 'Ejercicio 2026 · APROBADO';
const _sueldos = '5101 · Sueldos y salarios · Tecnología';
const _nube = '5204 · Nube y correo compartidos · Tecnología';

/// Sin ajustes en la lista, para que sus movimientos no se confundan con
/// las líneas del diálogo.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  Map<String, Object?> cambios = const {},
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {
      ...ejemplosPresupuesto,
      rutaDeLosAjustes: const <Object?>[],
      ...cambios,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

/// La lista que muestra [texto]. Se toca la lista y no su texto, porque
/// una pista no recibe el toque.
Finder _listaCon(Finder texto) => find.ancestor(
  of: texto,
  matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
);

Future<void> _elegir(WidgetTester tester, Finder lista, String opcion) async {
  await tester.tap(_listaCon(lista));
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('con el ejercicio aprobado, «Ajuste presupuestario» abre el '
      'diálogo con cada línea y su área', (tester) async {
    // Arrange
    await _montar(tester);

    // Act
    await tester.tap(find.text(_boton));
    await tester.pumpAndSettle();
    await tester.tap(_listaCon(find.text('Elige una línea').first));
    await tester.pumpAndSettle();

    // Assert: el área sale por su nombre, del catálogo de áreas.
    expect(find.text(_dialogo), findsOneWidget);
    expect(find.text(_sueldos), findsOneWidget);
    expect(find.text(_nube), findsOneWidget);
  });

  testWidgets('sin presupuesto.ajustar, «Ajuste presupuestario» se ve a 0.45 '
      'y no abre el diálogo', (tester) async {
    // Arrange
    final permisos = permisosDelAnalista.difference({'presupuesto.ajustar'});
    await _montar(tester, empresa: empresaCon(permisos: permisos));

    // Act
    await tester.tap(find.text(_boton));
    await tester.pumpAndSettle();

    // Assert: se ve, atenuado, en vez de esconderse (D52).
    final opacidad = tester.widget<Opacity>(
      find.ancestor(of: find.text(_boton), matching: find.byType(Opacity)),
    );
    expect(opacidad.opacity, 0.45);
    expect(find.text(_dialogo), findsNothing);
  });

  testWidgets('con el ejercicio en borrador no ofrece el ajuste', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      cambios: {rutaDeLaVista: vistaCon(estado: 'BORRADOR')},
    );

    // Assert: el borrador se edita; se ajusta lo aprobado (D32).
    expect(find.text(_boton), findsNothing);
  });

  testWidgets('registrar un ajuste cierra el diálogo y avisa que quedó '
      'pendiente', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await tester.tap(find.text(_boton));
    await tester.pumpAndSettle();
    await _elegir(tester, find.text('Elige una línea').first, _sueldos);
    await _elegir(tester, find.text('Elige una línea'), _nube);
    await tester.enterText(find.byType(TextField).first, '5,000.00');
    await tester.enterText(find.byType(TextField).last, 'La nube crece');
    await tester.pump();

    // Act
    await tester.tap(find.text('Registrar el ajuste'));
    await tester.pumpAndSettle();

    // Assert: el vigente no cambia hasta que otro usuario lo apruebe (D116).
    expect(cliente.enviados.single.ruta, rutaDeLosAjustes);
    expect(find.text(_dialogo), findsNothing);
    expect(
      find.text(
        'El ajuste quedó pendiente: el vigente cambia cuando lo apruebe '
        'otro usuario con presupuesto.aprobar.',
      ),
      findsOneWidget,
    );
  });
}
