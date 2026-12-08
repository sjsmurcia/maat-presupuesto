import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _rutaDeLosPeriodos = '$rutaDelEjercicio/periodos';
const _definir = 'Definir los períodos';
const _guardar = 'Guardar los períodos';

/// Monta el presupuesto en borrador, con los períodos trimestrales de la
/// vista de ejemplo.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  Map<String, Object?> cambios = const {},
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaPresupuesto(),
    respuestas: {
      ...ejemplosPresupuesto,
      rutaDeLaVista: vistaCon(estado: 'BORRADOR'),
      _rutaDeLosPeriodos: <Object?>[],
      ...cambios,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Finder _enElDialogo(Finder finder) =>
    find.descendant(of: find.byType(Dialog), matching: finder);

Future<void> _tocar(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Abre la lista que muestra [actual] y elige [opcion].
Future<void> _elegir(WidgetTester tester, String actual, String opcion) async {
  await _tocar(tester, _enElDialogo(find.text(actual)).first);
  await _tocar(tester, find.text(opcion).last);
}

void main() {
  testWidgets('el diálogo muestra cada período por sus meses, sin nombre', (
    tester,
  ) async {
    // Arrange
    await _montar(tester);

    // Act
    await _tocar(tester, find.text(_definir));

    // Assert (D57)
    expect(
      _enElDialogo(
        find.text(
          'Ahora: Ene – Mar · Abr – Jun · Jul – Sep · '
          'Oct – Dic',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('una opción rápida manda solo la opción y recarga la vista', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text(_definir));

    // Act: los rangos de la opción los arma la API (D33).
    await _elegir(tester, 'Propios', 'Cuatrimestral');
    await _tocar(tester, find.text(_guardar));

    // Assert
    expect(cliente.enviados.single.metodo, 'PUT');
    expect(cliente.enviados.single.ruta, _rutaDeLosPeriodos);
    expect(cliente.enviados.single.cuerpo, {'opcion': 'CUATRIMESTRAL'});
    expect(cliente.leidas.where((ruta) => ruta == rutaDeLaVista).length, 2);
  });

  testWidgets('los propios mandan los rangos de meses de cada fila', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);
    await _tocar(tester, find.text(_definir));

    // Act: el primero pasa a ser de enero a junio y se quita el segundo.
    await _elegir(tester, 'Marzo', 'Junio');
    await _tocar(tester, find.byTooltip('Quitar el período').at(1));
    await _tocar(tester, find.text(_guardar));

    // Assert
    expect(cliente.enviados.single.cuerpo, {
      'periodos': [
        [1, 6],
        [7, 9],
        [10, 12],
      ],
    });
  });

  testWidgets('agregar un período suma una fila desde el mes que sigue', (
    tester,
  ) async {
    // Arrange: sin períodos, se empieza con uno de enero a diciembre.
    final cliente = await _montar(
      tester,
      cambios: {
        rutaDeLaVista: {
          ...vistaCon(estado: 'BORRADOR'),
          'periodos': <Object?>[],
        },
      },
    );
    await _tocar(tester, find.text(_definir));

    // Act
    await _elegir(tester, 'Diciembre', 'Junio');
    await _tocar(tester, find.text('Agregar un período'));
    await _tocar(tester, find.text(_guardar));

    // Assert
    expect(cliente.enviados.single.cuerpo, {
      'periodos': [
        [1, 6],
        [7, 12],
      ],
    });
  });

  testWidgets('un rechazo de la API se lee en el diálogo, tal cual', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'Los períodos tienen que cubrir los 12 meses';
    await _montar(
      tester,
      cambios: {_rutaDeLosPeriodos: const ErrorDeApi(422, mensaje)},
    );
    await _tocar(tester, find.text(_definir));

    // Act
    await _tocar(tester, find.text(_guardar));

    // Assert
    expect(_enElDialogo(find.text(mensaje)), findsOneWidget);
  });

  testWidgets('sin presupuesto.editar, definirlos se ve atenuado', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      empresa: empresaCon(permisos: {'presupuesto.ver', 'presupuesto.aprobar'}),
    );

    // Assert: nunca se esconde (D52).
    final boton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(_definir),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(boton.onPressed, isNull);
  });

  testWidgets('el ejercicio aprobado ya no ofrece definirlos', (tester) async {
    // Arrange y Act: al aprobar quedan fijos (D33).
    await _montar(tester, cambios: {rutaDeLaVista: vistaCon()});

    // Assert
    expect(find.text(_definir), findsNothing);
  });
}
