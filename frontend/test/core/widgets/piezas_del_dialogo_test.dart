import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/tema/medidas_maat.dart';
import 'package:maat_presupuesto/core/tema/tema_maat.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';

const _meses = {10: 'Octubre', 11: 'Noviembre', 12: 'Diciembre'};

Future<void> _montar(WidgetTester tester, Widget campo) => tester.pumpWidget(
  MaterialApp(
    theme: temaMaat(TokensMaat.claro, Brightness.light),
    home: Scaffold(body: SizedBox(width: 300, child: campo)),
  ),
);

/// Abre un diálogo con los botones y devuelve lo que da al cerrarse.
Future<Future<Object?>> _abrirConBotones(
  WidgetTester tester, {
  VoidCallback? alConfirmar,
}) async {
  late Future<Object?> respuesta;
  await _montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => respuesta = showDialog<Object?>(
          context: context,
          builder: (_) => MarcoDelDialogo(
            children: [
              BotonesDelDialogo(verbo: 'Guardar', alConfirmar: alConfirmar),
            ],
          ),
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return respuesta;
}

void main() {
  testWidgets('CampoDelDialogo muestra su rótulo en versalitas sobre el '
      'control', (tester) async {
    // Arrange y Act
    await _montar(
      tester,
      CampoDelDialogo(
        rotulo: 'Monto (L)',
        child: Builder(
          builder: (context) =>
              TextField(decoration: decoracionDelDialogo(context)),
        ),
      ),
    );

    // Assert
    expect(find.text('MONTO (L)'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('decoracionDelDialogo dibuja el recuadro con el alto del campo, '
      'el mismo de una lista', (tester) async {
    // Arrange
    await _montar(
      tester,
      Builder(
        builder: (context) =>
            TextField(decoration: decoracionDelDialogo(context)),
      ),
    );
    double? alto;

    // Act: el primer rectángulo redondeado es el fondo del recuadro, que se
    // dibuja con el mismo rect que su borde.
    expect(
      find.byType(TextField),
      paints..something((metodo, argumentos) {
        if (metodo != #drawRRect) return false;
        alto = (argumentos.first as RRect).height;
        return true;
      }),
    );

    // Assert: lo dibujado, no solo el espacio que ocupa.
    expect(alto, MedidasMaat.campoDialogo);
  });

  testWidgets('ListaDelDialogo sin nada elegido muestra su pista', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      ListaDelDialogo<int>(
        valor: null,
        opciones: _meses,
        pista: 'Elige un mes',
        alElegir: (_) {},
      ),
    );

    // Assert
    expect(find.text('Elige un mes'), findsOneWidget);
  });

  testWidgets('ListaDelDialogo con un valor que no está entre las opciones '
      'lo muestra igual', (tester) async {
    // Arrange y Act: un centro copiado que ya no recibe, por ejemplo.
    await _montar(
      tester,
      ListaDelDialogo<String>(
        valor: 'CC-1100',
        opciones: const {'CC-1000': 'CC-1000 · Administración'},
        alElegir: (_) {},
      ),
    );

    // Assert
    expect(find.text('CC-1100'), findsOneWidget);
  });

  testWidgets('ListaDelDialogo al elegir una opción avisa su valor', (
    tester,
  ) async {
    // Arrange
    int? elegido;
    await _montar(
      tester,
      ListaDelDialogo<int>(
        valor: 10,
        opciones: _meses,
        alElegir: (mes) => elegido = mes,
      ),
    );

    // Act
    await tester.tap(find.text('Octubre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diciembre').last);
    await tester.pumpAndSettle();

    // Assert
    expect(elegido, 12);
  });

  testWidgets('SegmentadoDelDialogo marca el elegido en el color de la '
      'acción y avisa el que se toca', (tester) async {
    // Arrange
    final elegidos = <bool>[];
    await _montar(
      tester,
      SegmentadoDelDialogo(
        valor: true,
        opciones: const {true: 'De detalle', false: 'De grupo'},
        alElegir: elegidos.add,
      ),
    );
    final segmentado = tester.widget<SegmentedButton<bool>>(
      find.byType(SegmentedButton<bool>),
    );

    // Act
    await tester.tap(find.text('De grupo'));
    await tester.pump();

    // Assert
    expect(segmentado.selected, {true});
    final fondo = segmentado.style!.backgroundColor!;
    expect(fondo.resolve({WidgetState.selected}), TokensMaat.claro.accion);
    expect(elegidos, [false]);
  });

  testWidgets('BotonesDelDialogo sin alConfirmar deja el verbo a 0.45 y sin '
      'tocarse', (tester) async {
    // Arrange y Act
    await _abrirConBotones(tester);

    // Assert: se ve, atenuado, en vez de esconderse.
    final opacidad = tester.widget<Opacity>(
      find.ancestor(of: find.text('Guardar'), matching: find.byType(Opacity)),
    );
    expect(opacidad.opacity, 0.45);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
  });

  testWidgets('BotonesDelDialogo al tocar el verbo llama a alConfirmar', (
    tester,
  ) async {
    // Arrange
    var veces = 0;
    await _abrirConBotones(tester, alConfirmar: () => veces++);

    // Act
    await tester.tap(find.text('Guardar'));
    await tester.pump();

    // Assert: el diálogo lo cierra quien confirma, no el botón.
    expect(veces, 1);
    expect(find.text('Guardar'), findsOneWidget);
  });

  testWidgets('BotonesDelDialogo con «Cancelar» cierra el diálogo sin '
      'respuesta', (tester) async {
    // Arrange
    final respuesta = await _abrirConBotones(tester, alConfirmar: () {});

    // Act
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    // Assert: primero que se cerró, para no esperar una respuesta que no
    // llega.
    expect(find.text('Guardar'), findsNothing);
    expect(await respuesta, isNull);
  });

  testWidgets('abrirDialogo pone el velo de Maat y da lo que devuelve el '
      'diálogo', (tester) async {
    // Arrange
    late Future<String?> respuesta;
    await _montar(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => respuesta = abrirDialogo<String>(
            context,
            Builder(
              builder: (dialogo) => TextButton(
                onPressed: () => Navigator.of(dialogo).pop('listo'),
                child: const Text('Cerrar'),
              ),
            ),
          ),
          child: const Text('Abrir'),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    final velo = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);

    // Act
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    // Assert
    expect(velo.color, TokensMaat.claro.velo.withValues(alpha: 0.32));
    expect(await respuesta, 'listo');
  });
}
