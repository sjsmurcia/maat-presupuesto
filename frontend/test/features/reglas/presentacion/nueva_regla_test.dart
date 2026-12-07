import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/pantalla_reglas.dart';

import '../../../core/montar_pantalla.dart';

const _rutaDeLasReglas = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/reglas';
final Finder _nuevaRegla = find.text('Nueva regla');

/// Las reglas de los ejemplos y, después de un POST, también la versión
/// que se guardó, como la API al volver a pedirlas.
Map<String, Object?> _respuestasQueGuardan({
  List<Object?> versiones = const [],
}) {
  final guardadas = [...versiones];
  return {
    ...ejemplosReglas,
    ...ejemplosCuentas,
    _rutaDeLasReglas: (Object? cuerpo) {
      if (cuerpo case final Map<String, Object?> version) {
        guardadas.add({
          ...version,
          'id': 'rg-nueva',
          'creada_por': 'analista@ejemplo.test',
          'creada_en': '2026-10-05T15:00:00+00:00',
          'reemplazada_en': null,
        });
      }
      return guardadas;
    },
  };
}

Future<ClienteHttpFalso> _abrir(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  List<Object?>? versiones,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaReglas(),
    respuestas: _respuestasQueGuardan(
      versiones:
          versiones ?? ejemplosReglas[_rutaDeLasReglas]! as List<Object?>,
    ),
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _elegir(WidgetTester tester, String lista, String opcion) async {
  await _tocar(tester, find.byKey(ValueKey(lista)));
  await _tocar(tester, find.text(opcion).last);
}

/// Elige 5203 en CC-1920, que no tiene regla, y lo manda entero a CC-1600.
Future<void> _crearLaRegla(WidgetTester tester) async {
  await _tocar(tester, _nuevaRegla);
  await _elegir(tester, 'generico', 'CC-1920 · Nube compartida');
  await _elegir(tester, 'cuenta', '5203 · Alquiler');
  await _tocar(tester, find.text('Seguir'));
  await _elegir(tester, 'A-centro', 'CC-1600 · Tecnología');
  await _tocar(tester, find.text('Guardar la regla'));
}

double _opacidadDe(WidgetTester tester, Finder boton) => tester
    .widget<Opacity>(find.ancestor(of: boton, matching: find.byType(Opacity)))
    .opacity;

void main() {
  testWidgets('sin reglas.editar no se ve «Nueva regla»', (tester) async {
    // Act
    await _abrir(tester, empresa: empresaCon(permisos: {'tablero.ver'}));

    // Assert
    expect(_nuevaRegla, findsNothing);
  });

  testWidgets('sin mes abierto, «Nueva regla» se ve a 0.45 y no abre nada', (
    tester,
  ) async {
    // Arrange: una versión vale desde un mes abierto (D79).
    await _abrir(tester, empresa: empresaCon(mesAbierto: null));

    // Act
    await _tocar(tester, _nuevaRegla);

    // Assert
    expect(_opacidadDe(tester, _nuevaRegla), 0.45);
    expect(find.text('Seguir'), findsNothing);
  });

  testWidgets('guarda la regla del gasto elegido con el POST de las '
      'versiones', (tester) async {
    // Arrange
    final cliente = await _abrir(tester);

    // Act
    await _crearLaRegla(tester);

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', _rutaDeLasReglas));
    expect(enviado.cuerpo, {
      'generico': 'CC-1920',
      'cuenta': '5203',
      'mes_desde': mesAbiertoDemo,
      'fijos': <Object?>[],
      'pedazos': [
        {'porcentaje': '100', 'centro': 'CC-1600'},
      ],
    });
  });

  testWidgets('la regla guardada aparece en la lista bajo su genérico', (
    tester,
  ) async {
    // Arrange
    await _abrir(tester);

    // Act
    await _crearLaRegla(tester);

    // Assert: 5203 ya estaba en CC-1910 y ahora está también en CC-1920.
    final delGenerico = find.ancestor(
      of: find.text('CC-1920'),
      matching: find.byType(Column),
    );
    expect(
      find.descendant(of: delGenerico.first, matching: find.text('5203')),
      findsOneWidget,
    );
    expect(find.text('5203'), findsNWidgets(2));
  });

  testWidgets('sin reglas todavía, «Nueva regla» crea la primera', (
    tester,
  ) async {
    // Arrange
    await _abrir(tester, versiones: []);

    // Act
    await _crearLaRegla(tester);

    // Assert: el estado vacío deja lugar a la lista con la regla nueva.
    expect(find.text('Todavía no hay reglas en 2026'), findsNothing);
    expect(find.text('Regla del gasto 5203 en CC-1920'), findsOneWidget);
  });
}
