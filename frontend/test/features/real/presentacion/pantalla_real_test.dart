import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';
import 'package:maat_presupuesto/features/real/presentacion/pantalla_real.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/ejercicios/2026/real';
const _nombre = 'real-2026-10.xlsx';

/// Monta la pantalla con un diálogo de archivos falso que elige
/// [_nombre] y guarda cuántas veces se abrió.
Future<(ClienteHttpFalso, List<List<String>>)> _abrir(
  WidgetTester tester, {
  Object? vistaPrevia = vistaPreviaSinErrores,
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final pedidas = <List<String>>[];
  final cliente = await montarPantalla(
    tester,
    ProviderScope(
      overrides: [
        elegirArchivoProvider.overrideWithValue((extensiones) async {
          pedidas.add(extensiones);
          return (nombre: _nombre, bytes: Uint8List(0));
        }),
      ],
      child: const PantallaReal(),
    ),
    respuestas: {
      '$_ruta/vista-previa': vistaPrevia,
      _ruta: historialDeEjemplo,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return (cliente, pedidas);
}

/// Toca el último [texto]: en el diálogo, el verbo va encima del pie.
Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra el mes abierto y, al elegir el archivo, su vista '
      'previa', (tester) async {
    // Arrange
    await _abrir(tester);

    // Act
    await _tocar(tester, 'Elegir archivo');

    // Assert
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
    expect(find.text(_nombre), findsOneWidget);
    expect(find.text('Subir otro archivo'), findsOneWidget);
  });

  testWidgets('confirmar en el diálogo envía el archivo a …/real y muestra '
      'lo cargado', (tester) async {
    // Arrange
    final (cliente, _) = await _abrir(tester);
    await _tocar(tester, 'Elegir archivo');
    await _tocar(tester, 'Confirmar la carga');

    // Act: el verbo del diálogo
    await _tocar(tester, 'Confirmar la carga');

    // Assert
    final enviado = cliente.enviados.last;
    expect((enviado.metodo, enviado.ruta), ('POST', _ruta));
    expect(enviado.cuerpo, {'archivo': _nombre});
    expect(find.text('Se cargó el real de octubre 2026'), findsOneWidget);
  });

  testWidgets('cancelar el diálogo no envía la carga', (tester) async {
    // Arrange
    final (cliente, _) = await _abrir(tester);
    await _tocar(tester, 'Elegir archivo');
    await _tocar(tester, 'Confirmar la carga');

    // Act
    await _tocar(tester, 'Cancelar');

    // Assert: solo salió la vista previa
    expect(cliente.enviados.map((enviado) => enviado.ruta), [
      '$_ruta/vista-previa',
    ]);
    expect(find.text('¿Confirmar el real de octubre 2026?'), findsNothing);
  });

  for (final rechazo in const [
    ErrorDeApi(
      409,
      'El ejercicio 2026 tiene los 12 meses cerrados: ya no recibe '
      'archivos del real',
    ),
    ErrorDeApi(
      413,
      'El archivo pesa más de 4 MB, que es lo máximo que se puede subir',
    ),
  ]) {
    testWidgets('un ${rechazo.codigo} de la vista previa muestra su mensaje', (
      tester,
    ) async {
      // Arrange
      await _abrir(tester, vistaPrevia: rechazo);

      // Act
      await _tocar(tester, 'Elegir archivo');

      // Assert
      expect(find.text(rechazo.mensaje), findsOneWidget);
    });
  }

  testWidgets('sin real.cargar, «Elegir archivo» se ve a 0.45 y no abre '
      'el diálogo de archivos', (tester) async {
    // Arrange
    final sinPermiso = empresaCon(permisos: {'tablero.ver'});
    final (_, pedidas) = await _abrir(tester, empresa: sinPermiso);

    // Act
    await _tocar(tester, 'Elegir archivo');

    // Assert
    final atenuada = tester.widget<Opacity>(
      find.ancestor(
        of: find.text('Elegir archivo'),
        matching: find.byType(Opacity),
      ),
    );
    expect(atenuada.opacity, 0.45);
    expect(pedidas, isEmpty);
  });

  testWidgets('sin ejercicio actual muestra el estado y no llama a la API', (
    tester,
  ) async {
    // Arrange
    const sinEjercicio = EmpresaElegida(
      id: 'emp-demo',
      nombre: 'Empresa Demo',
      permisos: permisosDelAnalista,
      areas: null,
      ejercicioActual: null,
      mesAbierto: null,
      estadoPresupuesto: null,
    );

    // Act
    final (cliente, _) = await _abrir(tester, empresa: sinEjercicio);

    // Assert
    expect(find.text('Sin ejercicio actual'), findsOneWidget);
    expect(cliente.enviados, isEmpty);
  });
}
