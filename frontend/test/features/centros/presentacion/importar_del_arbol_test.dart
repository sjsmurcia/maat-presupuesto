import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/archivos/guardar_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';
import 'package:maat_presupuesto/features/centros/presentacion/importar_del_arbol.dart';
import 'package:maat_presupuesto/features/centros/presentacion/pantalla_centros.dart';

import '../../../core/montar_pantalla.dart';

const _empresa = '/empresas/emp-demo';
const _centros = '$_empresa/centros';
const _nombre = 'catalogo.xlsx';

/// Lo que la pantalla pidió afuera: las extensiones al elegir un archivo y
/// los archivos que guardó.
typedef _Pedidos = ({
  ClienteHttpFalso cliente,
  List<List<String>> extensiones,
  List<(String, Uint8List)> guardados,
});

/// Monta los centros y las áreas de ejemplo con [respuestas], un diálogo
/// de archivos que elige [_nombre] y un guardado falso. El test puede
/// cambiar [respuestas] después de montar: el falso las lee en cada pedido.
Future<_Pedidos> _montar(
  WidgetTester tester, {
  Map<String, Object?>? respuestas,
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final extensiones = <List<String>>[];
  final guardados = <(String, Uint8List)>[];
  final cliente = await montarPantalla(
    tester,
    ProviderScope(
      overrides: [
        elegirArchivoProvider.overrideWithValue((pedidas) async {
          extensiones.add(pedidas);
          return (nombre: _nombre, bytes: Uint8List(0));
        }),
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
  return (cliente: cliente, extensiones: extensiones, guardados: guardados);
}

/// Los dos árboles con su plantilla, su vista previa y su archivo: dos
/// centros y un área que entrarían, sin errores.
Map<String, Object?> _respuestas() => {
  ...ejemplosCentros,
  for (final arbol in Arbol.values) ...{
    '$_empresa/${arbol.name}/plantilla': [0x50, 0x4B, arbol.index],
    '$_empresa/${arbol.name}/archivo': <Object?>[],
  },
  '$_centros/vista-previa': {
    'centros': [
      {'codigo': 'CC-1930'},
      {'codigo': 'CC-1940'},
    ],
    'errores': <Object?>[],
  },
  '$_empresa/areas/vista-previa': {
    'areas': [
      {'codigo': 'A-12'},
    ],
    'errores': <Object?>[],
  },
};

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto).first);
  await tester.pumpAndSettle();
}

/// Abre la pestaña de [arbol], si no es la primera.
Future<void> _abrir(WidgetTester tester, Arbol arbol) async {
  if (arbol == Arbol.areas) await _tocar(tester, 'Áreas');
}

VistaPreviaDelArbol _vista(
  int cantidad, {
  List<ErrorDeFila> errores = const [],
}) => VistaPreviaDelArbol(cantidad: cantidad, errores: errores);

void main() {
  testWidgets('la cabecera ofrece «Plantilla» e «Importar»', (tester) async {
    // Arrange y Act
    await _montar(tester);

    // Assert
    for (final texto in ['Plantilla', 'Importar']) {
      final enLaCabecera = find.descendant(
        of: find.byType(MaatCabecera),
        matching: find.text(texto),
      );
      expect(enLaCabecera, findsOneWidget);
    }
  });

  for (final arbol in Arbol.values) {
    testWidgets('en la pestaña de ${arbol.name}, guarda su plantilla con los '
        'bytes de la API', (tester) async {
      // Arrange
      final pedidos = await _montar(tester);
      await _abrir(tester, arbol);

      // Act
      await _tocar(tester, 'Plantilla');

      // Assert
      final (nombre, bytes) = pedidos.guardados.single;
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

  for (final (arbol, titulo, nota, resumen, verbo) in [
    (
      Arbol.centros,
      'Importar centros',
      'Con una fila con error no se agrega ninguno. Un código que ya existe '
          'es un error de su fila: los centros que ya tienes no cambian.',
      'Los 2 centros están bien. Se agregan al catálogo; los que ya tienes '
          'no cambian.',
      'Agregar los 2 centros',
    ),
    (
      Arbol.areas,
      'Importar áreas',
      'Con una fila con error no se agrega ninguna. Un código que ya existe '
          'es un error de su fila: las áreas que ya tienes no cambian.',
      'El área está bien. Se agrega al catálogo; las que ya tienes no '
          'cambian.',
      'Agregar el área',
    ),
  ]) {
    testWidgets('en la pestaña de ${arbol.name}, importa su archivo con su '
        'vista previa y vuelve a pedir el catálogo', (tester) async {
      // Arrange
      final pedidos = await _montar(tester);
      await _abrir(tester, arbol);
      await _tocar(tester, 'Importar');
      final vistaPrevia = [
        for (final texto in [titulo, nota, resumen, _nombre])
          find.text(texto).evaluate().length,
      ];

      // Act
      await _tocar(tester, verbo);

      // Assert
      expect(pedidos.extensiones.single, ['csv', 'xlsx']);
      expect(vistaPrevia, [1, 1, 1, 1]);
      final rutas = pedidos.cliente.enviados.map((enviado) => enviado.ruta);
      expect(rutas, [
        '$_empresa/${arbol.name}/vista-previa',
        '$_empresa/${arbol.name}/archivo',
      ]);
      expect(pedidos.cliente.leidas.where((ruta) => ruta == _centros), [
        _centros,
        _centros,
      ]);
    });
  }

  testWidgets('sin catalogo.editar, los dos se ven a 0.45 y no hacen '
      'nada', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    final pedidos = await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, 'Plantilla');
    await _tocar(tester, 'Importar');

    // Assert
    for (final texto in ['Plantilla', 'Importar']) {
      final atenuado = tester.widget<Opacity>(
        find.ancestor(of: find.text(texto), matching: find.byType(Opacity)),
      );
      expect(atenuado.opacity, 0.45);
    }
    expect(pedidos.guardados, isEmpty);
    expect(pedidos.extensiones, isEmpty);
  });

  group('vistaDelArbol', () {
    for (final (arbol, cantidad, resumen, verbo) in [
      (
        Arbol.centros,
        1,
        'El centro está bien. Se agrega al catálogo; los que ya tienes no '
            'cambian.',
        'Agregar el centro',
      ),
      (
        Arbol.areas,
        1200,
        'Las 1,200 áreas están bien. Se agregan al catálogo; las que ya '
            'tienes no cambian.',
        'Agregar las 1,200 áreas',
      ),
    ]) {
      test('con $cantidad de ${arbol.name} habla en su número y su '
          'género', () {
        // Act
        final vista = vistaDelArbol(arbol, _vista(cantidad));

        // Assert
        expect(vista.resumen, resumen);
        expect(vista.verbo, verbo);
      });
    }

    for (final (arbol, verbo) in [
      (Arbol.centros, 'Agregar los centros'),
      (Arbol.areas, 'Agregar las áreas'),
    ]) {
      test('con errores en ${arbol.name} el verbo no dice cuántos, y pasa '
          'los errores', () {
        // Arrange
        const error = ErrorDeFila(fila: 4, mensaje: 'El código ya existe');

        // Act
        final vista = vistaDelArbol(arbol, _vista(2, errores: [error]));

        // Assert
        expect(vista.verbo, verbo);
        expect(vista.errores, [error]);
      });
    }
  });
}
