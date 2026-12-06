import 'dart:typed_data';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/archivos/error_de_fila.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_cabecera.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/vista_previa_de_lineas.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/importar_lineas.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _lineas = '$rutaDelEjercicio/lineas';
const _nombre = 'lineas-2026.xlsx';
const Map<String, Object?> _sinErrores = {
  'lineas': 2,
  'total': '1036200.00',
  'errores': <Object?>[],
};

/// Monta el presupuesto con un diálogo de archivos que elige [_nombre], o
/// ninguno si [eligeUnArchivo] es falso. Devuelve el cliente y las
/// extensiones que se pidieron.
Future<(ClienteHttpFalso, List<List<String>>)> _montar(
  WidgetTester tester, {
  Map<String, Object?>? respuestas,
  EmpresaElegida empresa = empresaDePrueba,
  bool eligeUnArchivo = true,
}) async {
  final extensiones = <List<String>>[];
  final cliente = await montarPantalla(
    tester,
    ProviderScope(
      overrides: [
        elegirArchivoProvider.overrideWithValue((pedidas) async {
          extensiones.add(pedidas);
          return eligeUnArchivo ? (nombre: _nombre, bytes: Uint8List(0)) : null;
        }),
      ],
      child: const PantallaPresupuesto(),
    ),
    respuestas: respuestas ?? _enBorrador(),
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return (cliente, extensiones);
}

Map<String, Object?> _enBorrador({List<Object?>? lineas}) => {
  ...ejemplosPresupuesto,
  rutaDeLaVista: vistaCon(estado: 'BORRADOR', lineas: lineas, cuentas: lineas),
  '$_lineas/vista-previa': _sinErrores,
  '$_lineas/archivo': _sinErrores,
};

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto).first);
  await tester.pumpAndSettle();
}

VistaPreviaDeLineas _vista(
  int lineas, {
  List<ErrorDeFila> errores = const [],
}) => VistaPreviaDeLineas(
  lineas: lineas,
  total: Decimal.parse('1036200.00'),
  errores: errores,
);

void main() {
  for (final (caso, lineas) in [('con lineas', null), ('vacio', <Object?>[])]) {
    testWidgets('en el borrador, la cabecera importa líneas ($caso)', (
      tester,
    ) async {
      // Arrange y Act
      await _montar(tester, respuestas: _enBorrador(lineas: lineas));

      // Assert
      final enLaCabecera = find.descendant(
        of: find.byType(MaatCabecera),
        matching: find.text('Importar líneas'),
      );
      expect(enLaCabecera, findsOneWidget);
    });
  }

  testWidgets('lo aprobado no importa líneas', (tester) async {
    // Arrange y Act
    await _montar(tester, respuestas: ejemplosPresupuesto);

    // Assert
    expect(find.text('Importar líneas'), findsNothing);
  });

  testWidgets('pide un csv o un xlsx y muestra la vista previa del archivo', (
    tester,
  ) async {
    // Arrange
    final (cliente, extensiones) = await _montar(tester);

    // Act
    await _tocar(tester, 'Importar líneas');

    // Assert
    expect(extensiones.single, ['csv', 'xlsx']);
    expect(find.text(_nombre), findsOneWidget);
    expect(
      find.text(
        'Las 2 líneas están bien: L 1,036,200.00 en el año. Se agregan al '
        'borrador; las que ya tienes no cambian.',
      ),
      findsOneWidget,
    );
    expect(cliente.enviados.single.ruta, '$_lineas/vista-previa');
  });

  testWidgets('al agregarlas, sube el archivo y vuelve a pedir el '
      'presupuesto', (tester) async {
    // Arrange
    final (cliente, _) = await _montar(tester);
    await _tocar(tester, 'Importar líneas');

    // Act
    await _tocar(tester, 'Agregar las 2 líneas');

    // Assert
    final enviado = cliente.enviados.last;
    expect(enviado.ruta, '$_lineas/archivo');
    expect(enviado.cuerpo, {'archivo': _nombre});
    final vistas = cliente.leidas.where((ruta) => ruta == rutaDeLaVista);
    expect(vistas.length, 2);
  });

  testWidgets('si no elige un archivo, no sube nada', (tester) async {
    // Arrange
    final (cliente, _) = await _montar(tester, eligeUnArchivo: false);

    // Act
    await _tocar(tester, 'Importar líneas');

    // Assert
    expect(cliente.enviados, isEmpty);
  });

  testWidgets('sin presupuesto.editar, «Importar líneas» se ve a 0.45 y no '
      'abre el diálogo de archivos', (tester) async {
    // Arrange
    final sinEditar = empresaCon(
      permisos: permisosDelAnalista.difference({'presupuesto.editar'}),
    );
    final (_, extensiones) = await _montar(tester, empresa: sinEditar);

    // Act
    await _tocar(tester, 'Importar líneas');

    // Assert
    final atenuado = tester.widget<Opacity>(
      find.ancestor(
        of: find.text('Importar líneas'),
        matching: find.byType(Opacity),
      ),
    );
    expect(atenuado.opacity, 0.45);
    expect(extensiones, isEmpty);
  });

  group('vistaDeLasLineas', () {
    test('con una línea habla en singular', () {
      // Act
      final vista = vistaDeLasLineas(_vista(1));

      // Assert
      expect(
        vista.resumen,
        'La línea está bien: L 1,036,200.00 en el año. Se agrega al '
        'borrador; las que ya tienes no cambian.',
      );
      expect(vista.verbo, 'Agregar la línea');
    });

    test('con miles de líneas pone la coma en la cantidad', () {
      // Act
      final vista = vistaDeLasLineas(_vista(1200));

      // Assert
      expect(vista.resumen, startsWith('Las 1,200 líneas están bien'));
      expect(vista.verbo, 'Agregar las 1,200 líneas');
    });

    test('con errores el verbo no dice cuántas, y pasa los errores', () {
      // Arrange
      const error = ErrorDeFila(fila: 3, mensaje: 'La cuenta 9999 no existe');

      // Act
      final vista = vistaDeLasLineas(_vista(1, errores: [error]));

      // Assert
      expect(vista.verbo, 'Agregar las líneas');
      expect(vista.errores, [error]);
    });
  });
}
