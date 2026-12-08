import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

/// La primera línea de los ejemplos: 4101, ventas de contado, parejo.
const _linea = '$rutaDelEjercicio/lineas/lin-1';
const _mover = 'Mover los meses';
const _borrar = 'Borrar la línea';

Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  String estado = 'BORRADOR',
  Map<String, Object?> respuestas = const {},
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {
      ...ejemplosPresupuesto,
      rutaDeLaVista: vistaCon(estado: estado),
      ...respuestas,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

int _vecesQueSeLeyoLaVista(ClienteHttpFalso cliente) =>
    cliente.leidas.where((ruta) => ruta == rutaDeLaVista).length;

void main() {
  testWidgets('mover los meses envía los 12 que quedan y vuelve a pedir el '
      'presupuesto (D56)', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_mover).first);
    await tester.enterText(find.byType(TextField).at(5), '500,000.00');
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Guardar los meses'));

    // Assert: los demás meses quedan como estaban.
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('PUT', '$_linea/montos'));
    expect(enviado.cuerpo, {
      'montos': [
        for (var mes = 1; mes <= 12; mes++) mes == 6 ? '500000' : '450000',
      ],
    });
    expect(_vecesQueSeLeyoLaVista(cliente), 2);
  });

  testWidgets('un rechazo al mover los meses se muestra tal cual, con el '
      'diálogo abierto', (tester) async {
    // Arrange
    const negativo = 'El monto de junio no puede ser negativo';
    await _montar(
      tester,
      respuestas: {'$_linea/montos': const ErrorDeApi(422, negativo)},
    );
    await _tocar(tester, find.byTooltip(_mover).first);

    // Act
    await _tocar(tester, find.text('Guardar los meses'));

    // Assert
    expect(find.text(negativo), findsOneWidget);
    expect(find.text('Guardar los meses'), findsOneWidget);
  });

  testWidgets('borrar pide confirmar, envía el DELETE y vuelve a pedir el '
      'presupuesto (D59)', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_borrar).first);

    // Act
    await _tocar(tester, find.text(_borrar).last);

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('DELETE', _linea));
    expect(_vecesQueSeLeyoLaVista(cliente), 2);
  });

  testWidgets('cancelar el borrado no envía nada', (tester) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.byTooltip(_borrar).first);

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(cliente.enviados, isEmpty);
  });

  testWidgets('sin presupuesto.editar, las acciones de la línea se ven a '
      '0.45', (tester) async {
    // Arrange y Act
    await _montar(tester, empresa: empresaCon(permisos: {'presupuesto.ver'}));

    // Assert
    final atenuadas = tester.widget<Opacity>(
      find
          .ancestor(
            of: find.byTooltip(_mover).first,
            matching: find.byType(Opacity),
          )
          .first,
    );
    expect(atenuadas.opacity, 0.45);
  });

  testWidgets('aprobado, las líneas ya no se mueven ni se borran: cambian '
      'con ajustes (D31)', (tester) async {
    // Arrange y Act
    await _montar(tester, estado: 'APROBADO');

    // Assert
    expect(find.byTooltip(_mover), findsNothing);
    expect(find.byTooltip(_borrar), findsNothing);
  });
}
