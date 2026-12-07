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
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/datos/vista_previa_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/importar_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/presentacion/pantalla_cuentas.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/cuentas';
const _nombre = 'cuentas.xlsx';
const _plantilla = '$_ruta/plantilla';
const Map<String, Object?> _sinErrores = {
  'cuentas': [
    {'codigo': '5', 'es_detalle': false},
    {'codigo': '5101', 'es_detalle': true},
    {'codigo': '5102', 'es_detalle': true},
  ],
  'errores': <Object?>[],
};

/// Lo que la pantalla pidió afuera: las extensiones al elegir un archivo y
/// los archivos que guardó.
typedef _Pedidos = ({
  ClienteHttpFalso cliente,
  List<List<String>> extensiones,
  List<(String, Uint8List)> guardados,
});

/// Monta el catálogo con [respuestas], un diálogo de archivos que elige
/// [_nombre] y un guardado falso. El test puede cambiar [respuestas]
/// después de montar: el falso las lee en cada pedido.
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
      child: const PantallaCuentas(),
    ),
    respuestas: respuestas ?? _respuestas(),
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return (cliente: cliente, extensiones: extensiones, guardados: guardados);
}

Map<String, Object?> _respuestas({bool estaVacio = false}) => {
  _ruta: estaVacio ? <Object?>[] : ejemplosCuentas[_ruta],
  _plantilla: [0x50, 0x4B],
  '$_ruta/vista-previa': _sinErrores,
  '$_ruta/archivo': <Object?>[],
};

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto).first);
  await tester.pumpAndSettle();
}

VistaPreviaDeCuentas _vista(
  int cuentas, {
  int deDetalle = 0,
  List<ErrorDeFila> errores = const [],
}) => VistaPreviaDeCuentas(
  cuentas: cuentas,
  deDetalle: deDetalle,
  errores: errores,
);

void main() {
  for (final estaVacio in [false, true]) {
    testWidgets('la cabecera descarga la plantilla e importa el catálogo '
        '(vacío: $estaVacio)', (tester) async {
      // Arrange y Act
      await _montar(tester, respuestas: _respuestas(estaVacio: estaVacio));

      // Assert
      for (final texto in ['Descargar la plantilla', 'Importar catálogo']) {
        final enLaCabecera = find.descendant(
          of: find.byType(MaatCabecera),
          matching: find.text(texto),
        );
        expect(enLaCabecera, findsOneWidget);
      }
    });
  }

  testWidgets('guarda la plantilla del catálogo con los bytes de la API', (
    tester,
  ) async {
    // Arrange
    final pedidos = await _montar(tester);

    // Act
    await _tocar(tester, 'Descargar la plantilla');

    // Assert
    final (nombre, bytes) = pedidos.guardados.single;
    expect(nombre, 'plantilla-cuentas.xlsx');
    expect(bytes, [0x50, 0x4B]);
  });

  testWidgets('un rechazo de la plantilla se ve en un banner, y se quita al '
      'descargarla', (tester) async {
    // Arrange
    final respuestas = _respuestas();
    const rechazo = 'No tienes permiso para editar el catálogo.';
    respuestas[_plantilla] = const ErrorDeApi(403, rechazo);
    await _montar(tester, respuestas: respuestas);

    // Act
    await _tocar(tester, 'Descargar la plantilla');
    final conRechazo = find.text(rechazo).evaluate().length;
    respuestas[_plantilla] = [0x50, 0x4B];
    await _tocar(tester, 'Descargar la plantilla');

    // Assert
    expect(conRechazo, 1);
    expect(find.text(rechazo), findsNothing);
  });

  testWidgets('«Importar catálogo» pide un csv o un xlsx y muestra la vista '
      'previa del archivo', (tester) async {
    // Arrange
    final pedidos = await _montar(tester);

    // Act
    await _tocar(tester, 'Importar catálogo');

    // Assert
    expect(pedidos.extensiones.single, ['csv', 'xlsx']);
    expect(find.text(_nombre), findsOneWidget);
    expect(
      find.text(
        'Las 3 cuentas están bien: 2 de detalle. Se agregan al catálogo; '
        'las que ya tienes no cambian.',
      ),
      findsOneWidget,
    );
    expect(pedidos.cliente.enviados.single.ruta, '$_ruta/vista-previa');
  });

  testWidgets('al agregarlas, sube el archivo y vuelve a pedir el '
      'catálogo', (tester) async {
    // Arrange
    final pedidos = await _montar(tester);
    await _tocar(tester, 'Importar catálogo');

    // Act
    await _tocar(tester, 'Agregar las 3 cuentas');

    // Assert
    final enviado = pedidos.cliente.enviados.last;
    expect(enviado.ruta, '$_ruta/archivo');
    expect(enviado.cuerpo, {'archivo': _nombre});
    expect(pedidos.cliente.leidas.where((ruta) => ruta == _ruta).length, 2);
  });

  testWidgets('sin catalogo.editar, los dos se ven a 0.45 y no hacen '
      'nada', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'catalogo.editar'}),
    );
    final pedidos = await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, 'Descargar la plantilla');
    await _tocar(tester, 'Importar catálogo');

    // Assert
    for (final texto in ['Descargar la plantilla', 'Importar catálogo']) {
      final atenuado = tester.widget<Opacity>(
        find.ancestor(of: find.text(texto), matching: find.byType(Opacity)),
      );
      expect(atenuado.opacity, 0.45);
    }
    expect(pedidos.guardados, isEmpty);
    expect(pedidos.extensiones, isEmpty);
  });

  group('vistaDeLasCuentas', () {
    test('con una cuenta habla en singular', () {
      // Act
      final vista = vistaDeLasCuentas(_vista(1, deDetalle: 1));

      // Assert
      expect(
        vista.resumen,
        'La cuenta está bien. Se agrega al catálogo; las que ya tienes no '
        'cambian.',
      );
      expect(vista.verbo, 'Agregar la cuenta');
    });

    test('con miles de cuentas pone la coma en las cantidades', () {
      // Act
      final vista = vistaDeLasCuentas(_vista(1200, deDetalle: 1050));

      // Assert
      expect(
        vista.resumen,
        startsWith('Las 1,200 cuentas están bien: 1,050 de detalle.'),
      );
      expect(vista.verbo, 'Agregar las 1,200 cuentas');
    });

    test('con errores el verbo no dice cuántas, y pasa los errores', () {
      // Arrange
      const error = ErrorDeFila(fila: 4, mensaje: 'La cuenta 5101 ya existe');

      // Act
      final vista = vistaDeLasCuentas(_vista(2, errores: [error]));

      // Assert
      expect(vista.verbo, 'Agregar las cuentas');
      expect(vista.errores, [error]);
    });
  });
}
