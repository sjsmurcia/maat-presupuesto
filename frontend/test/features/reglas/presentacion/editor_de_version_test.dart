import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';
import 'package:maat_presupuesto/features/reglas/presentacion/pantalla_reglas.dart';

import '../../../core/montar_pantalla.dart';
import '../cliente_que_rechaza.dart';

const _rutaDeLasReglas = '/empresas/$idEmpresaDemo/ejercicios/$anioDemo/reglas';
final Finder _nuevaVersion = find.text('Nueva versión');
final Finder _guardar = find.text('Guardar la versión');
final Finder _centroDelUltimoFijo = find.byType(DropdownButton<String>).last;

/// Con [espera], el GET de las reglas responde recién cuando el test la
/// completa: así se ve la pantalla mientras las vuelve a pedir.
class _ClienteQueDemoraLasReglas extends ClienteHttpFalso {
  _ClienteQueDemoraLasReglas(super._respuestas);

  Completer<void>? espera;

  @override
  Future<Object?> obtener(
    String ruta, {
    Map<String, String> parametros = const {},
  }) async {
    if (ruta == _rutaDeLasReglas) await espera?.future;
    return super.obtener(ruta, parametros: parametros);
  }
}

Future<ClienteHttpFalso> _abrirEn5203(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  ClienteHttpFalso Function(Map<String, Object?>) crearCliente =
      ClienteHttpFalso.new,
}) async {
  final cliente = await montarPantalla(
    tester,
    const PantallaReglas(),
    respuestas: ejemplosReglas,
    empresa: empresa,
    crearCliente: crearCliente,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('5203'));
  await tester.pumpAndSettle();
  return cliente;
}

/// El editor crece con sus filas: lo que se toca primero se trae a la vista.
Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

/// Escribir habilita «Guardar» recién en el cuadro siguiente.
Future<void> _escribir(WidgetTester tester, Finder campo, String texto) async {
  await tester.enterText(campo, texto);
  await tester.pump();
}

double _opacidadDe(WidgetTester tester, Finder boton) => tester
    .widget<Opacity>(find.ancestor(of: boton, matching: find.byType(Opacity)))
    .opacity;

void main() {
  for (final (caso, empresa) in [
    ('sin reglas.editar', empresaCon(permisos: {'tablero.ver'})),
    ('sin mes abierto', empresaCon(mesAbierto: null)),
  ]) {
    testWidgets('$caso, «Nueva versión» se ve a 0.45 y no abre el editor', (
      tester,
    ) async {
      // Arrange
      await _abrirEn5203(tester, empresa: empresa);

      // Act
      await _tocar(tester, _nuevaVersion);

      // Assert
      expect(_opacidadDe(tester, _nuevaVersion), 0.45);
      expect(_guardar, findsNothing);
    });
  }

  testWidgets('guarda una copia de la versión que se mira desde el mes '
      'abierto', (tester) async {
    // Arrange
    final cliente = await _abrirEn5203(tester);
    await _tocar(tester, _nuevaVersion);

    // Act
    await _tocar(tester, _guardar);

    // Assert: se copian los fijos y los pedazos de la vigente (D79).
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', _rutaDeLasReglas));
    expect(enviado.cuerpo, {
      'generico': 'CC-1910',
      'cuenta': '5203',
      'mes_desde': mesAbiertoDemo,
      'fijos': [
        {'centro': 'CC-1990', 'monto': '15000.00'},
      ],
      'pedazos': [
        {'porcentaje': '40', 'centro': 'CC-1000'},
        {
          'porcentaje': '60',
          'base_id': 'base-metros',
          'toda_la_base': true,
          'destinos': <String>[],
        },
      ],
    });
    expect(_guardar, findsNothing);
  });

  testWidgets('guarda desde el mes que se elige', (tester) async {
    // Arrange
    final cliente = await _abrirEn5203(tester);
    await _tocar(tester, _nuevaVersion);

    // Act
    await _tocar(tester, find.text('Octubre 2026 (abierto)'));
    await _tocar(tester, find.text('Diciembre 2026').last);
    await _tocar(tester, _guardar);

    // Assert
    final cuerpo = cliente.enviados.single.cuerpo! as Map<String, Object?>;
    expect(cuerpo['mes_desde'], 12);
  });

  testWidgets('un rechazo de la API se ve tal cual y el editor sigue '
      'abierto', (tester) async {
    // Arrange
    const mensaje = 'Los porcentajes tienen que sumar 100 y suma 95';
    await _abrirEn5203(
      tester,
      crearCliente: (respuestas) =>
          ClienteQueRechaza(respuestas, const ErrorDeApi(422, mensaje)),
    );
    await _tocar(tester, _nuevaVersion);

    // Act
    await _tocar(tester, _guardar);

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(_guardar, findsOneWidget);
  });

  testWidgets('después de guardar, la pantalla sigue en el gasto que se '
      'editó', (tester) async {
    // Arrange
    final cliente =
        await _abrirEn5203(tester, crearCliente: _ClienteQueDemoraLasReglas.new)
            as _ClienteQueDemoraLasReglas;
    await _tocar(tester, _nuevaVersion);
    final espera = cliente.espera = Completer<void>();

    // Act: la API tarda en mandar las reglas otra vez.
    await tester.tap(_guardar);
    await tester.pump();
    await tester.pump();
    espera.complete();
    await tester.pumpAndSettle();

    // Assert: el gasto elegido no cambia.
    expect(find.text('Regla del gasto 5203 en CC-1910'), findsOneWidget);
  });

  group('los montos fijos', () {
    Future<List<Object?>> fijosGuardados(ClienteHttpFalso cliente) async {
      final cuerpo = cliente.enviados.single.cuerpo! as Map<String, Object?>;
      return cuerpo['fijos']! as List<Object?>;
    }

    testWidgets('uno nuevo se guarda con su centro y el monto escrito', (
      tester,
    ) async {
      // Arrange
      final cliente = await _abrirEn5203(tester);
      await _tocar(tester, _nuevaVersion);

      // Act
      await _tocar(tester, find.text('Agregar un monto fijo'));
      await _tocar(tester, _centroDelUltimoFijo);
      await _tocar(tester, find.text('CC-1100 · Contabilidad').last);
      await _escribir(tester, find.byType(TextField).last, '2500.50');
      await _tocar(tester, _guardar);

      // Assert
      expect(await fijosGuardados(cliente), [
        {'centro': 'CC-1990', 'monto': '15000.00'},
        {'centro': 'CC-1100', 'monto': '2500.50'},
      ]);
    });

    testWidgets('solo se ofrecen los centros que reciben de una regla', (
      tester,
    ) async {
      // Arrange
      await _abrirEn5203(tester);
      await _tocar(tester, _nuevaVersion);
      await _tocar(tester, find.text('Agregar un monto fijo'));

      // Act
      await _tocar(tester, _centroDelUltimoFijo);

      // Assert: un genérico no recibe (D81).
      expect(find.text('CC-1000 · Administración'), findsWidgets);
      expect(find.text('CC-1910 · Servicios Generales'), findsNothing);
    });

    testWidgets('uno que se cambia se guarda con su monto nuevo', (
      tester,
    ) async {
      // Arrange
      final cliente = await _abrirEn5203(tester);
      await _tocar(tester, _nuevaVersion);

      // Act
      await _escribir(tester, find.byType(TextField), '16000');
      await _tocar(tester, _guardar);

      // Assert
      expect(await fijosGuardados(cliente), [
        {'centro': 'CC-1990', 'monto': '16000'},
      ]);
    });

    testWidgets('uno que se quita no se guarda', (tester) async {
      // Arrange
      final cliente = await _abrirEn5203(tester);
      await _tocar(tester, _nuevaVersion);

      // Act
      await _tocar(tester, find.byTooltip('Quitar este monto fijo'));
      await _tocar(tester, _guardar);

      // Assert
      expect(await fijosGuardados(cliente), isEmpty);
    });

    testWidgets('mientras uno no tiene centro, «Guardar» se ve a 0.45 y no '
        'manda nada', (tester) async {
      // Arrange
      final cliente = await _abrirEn5203(tester);
      await _tocar(tester, _nuevaVersion);

      // Act
      await _tocar(tester, find.text('Agregar un monto fijo'));
      await _tocar(tester, _guardar);

      // Assert
      expect(_opacidadDe(tester, _guardar), 0.45);
      expect(cliente.enviados, isEmpty);
    });
  });
}
