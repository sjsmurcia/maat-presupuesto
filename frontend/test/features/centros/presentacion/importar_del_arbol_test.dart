import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const _empresa = '/empresas/emp-demo';
const _centros = '$_empresa/centros';

/// Monta los centros y las áreas de ejemplo con [respuestas] y un guardado
/// falso, y devuelve lo que guardó. El test puede cambiar [respuestas]
/// después de montar: el falso las lee en cada pedido.
Future<List<(String, Uint8List)>> _montar(
  WidgetTester tester, {
  Map<String, Object?>? respuestas,
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final guardados = <(String, Uint8List)>[];
  await montarPantalla(
    tester,
    ProviderScope(
      overrides: [
        guardarArchivoProvider.overrideWithValue((nombre, bytes) async {
          guardados.add((nombre, bytes));
        }),
      ],
      child: const PantallaCentros(),
    ),
    respuestas: respuestas ?? _respuestas(),
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return guardados;
}

/// Los dos árboles con su plantilla.
Map<String, Object?> _respuestas() => {
  ...ejemplosCentros,
  for (final arbol in Arbol.values)
    '$_empresa/${arbol.name}/plantilla': [0x50, 0x4B, arbol.index],
};

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto).first);
  await tester.pumpAndSettle();
}

/// Abre la pestaña de [arbol], si no es la primera.
Future<void> _abrir(WidgetTester tester, Arbol arbol) async {
  if (arbol == Arbol.areas) await _tocar(tester, 'Áreas');
}

void main() {
  testWidgets('la cabecera ofrece «Plantilla»', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    final enLaCabecera = find.descendant(
      of: find.byType(MaatCabecera),
      matching: find.text('Plantilla'),
    );
    expect(enLaCabecera, findsOneWidget);
  });

  for (final arbol in Arbol.values) {
    testWidgets('en la pestaña de ${arbol.name}, guarda su plantilla con los '
        'bytes de la API', (tester) async {
      // Arrange
      final guardados = await _montar(tester);
      await _abrir(tester, arbol);

      // Act
      await _tocar(tester, 'Plantilla');

      // Assert
      final (nombre, bytes) = guardados.single;
      expect(nombre, 'plantilla-${arbol.name}.xlsx');
      expect(bytes, [0x50, 0x4B, arbol.index]);
    });
  }

  testWidgets('un rechazo de la plantilla se ve en un banner, y se quita al '
      'descargarla', (tester) async {
    // Arrange
    final respuestas = _respuestas();
    const rechazo = 'No tienes permiso para editar el catálogo.';
    respuestas['$_centros/plantilla'] = const ErrorDeApi(403, rechazo);
    await _montar(tester, respuestas: respuestas);

    // Act
    await _tocar(tester, 'Plantilla');
    final conRechazo = find.text(rechazo).evaluate().length;
    respuestas['$_centros/plantilla'] = [0x50, 0x4B];
    await _tocar(tester, 'Plantilla');

    // Assert
    expect(conRechazo, 1);
    expect(find.text(rechazo), findsNothing);
  });

  testWidgets('sin catalogo.editar, «Plantilla» se ve a 0.45 y no hace '
      'nada', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    final guardados = await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, 'Plantilla');

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(of: find.text('Plantilla'), matching: find.byType(Opacity)),
    );
    expect(atenuado.opacity, 0.45);
    expect(guardados, isEmpty);
  });
}
