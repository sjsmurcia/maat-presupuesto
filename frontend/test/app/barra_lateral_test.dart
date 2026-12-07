import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/barra_lateral.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/montar_pantalla.dart';
import '../core/widgets/montar.dart';

/// El ítem de la barra que tiene ese título: el `Semantics` que dice si
/// está seleccionado.
Finder _item(String titulo) => find.ancestor(
  of: find.text(titulo),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Semantics &&
        w.properties.button == true &&
        w.properties.selected != null,
  ),
);

bool _estaSeleccionado(WidgetTester tester, Destino destino) =>
    tester.widget<Semantics>(_item(destino.titulo)).properties.selected!;

/// La marca de 2px del ítem activo es el único `Container` con el color de
/// acción.
final Finder _marcaActiva = find.byWidgetPredicate(
  (w) => w is Container && w.color == TokensMaat.claro.accion,
);

const _correo = 'analista@ejemplo.test';

/// La barra del analista con la sesión iniciada en la empresa demo.
const _barraConSesion = BarraLateral(
  activo: null,
  empresa: empresaDePrueba,
  correo: _correo,
);

void main() {
  testWidgets('la barra al montarse muestra la marca y los tres grupos en '
      'mayúsculas', (tester) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert
    expect(find.text('Maat'), findsOneWidget);
    expect(find.text('CONTROL'), findsOneWidget);
    expect(find.text('CIERRE'), findsOneWidget);
    expect(find.text('CATÁLOGOS'), findsOneWidget);
  });

  testWidgets('la barra al montarse pone los grupos en el orden del menú', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert
    final control = tester.getTopLeft(find.text('CONTROL')).dy;
    final cierre = tester.getTopLeft(find.text('CIERRE')).dy;
    final catalogos = tester.getTopLeft(find.text('CATÁLOGOS')).dy;
    expect(control, lessThan(cierre));
    expect(cierre, lessThan(catalogos));
  });

  testWidgets('la barra al montarse muestra los siete destinos', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert: cada destino es un ítem de la barra.
    for (final destino in Destino.values) {
      expect(_item(destino.titulo), findsOneWidget);
    }
  });

  for (final activo in Destino.values) {
    testWidgets('la barra con ${activo.name} activo marca solo ese destino', (
      tester,
    ) async {
      // Arrange y Act
      await montar(tester, BarraLateral(activo: activo));

      // Assert
      for (final destino in Destino.values) {
        expect(_estaSeleccionado(tester, destino), destino == activo);
      }
      expect(
        find.descendant(of: _item(activo.titulo), matching: _marcaActiva),
        findsOneWidget,
      );
    });
  }

  testWidgets('la barra con la empresa elegida muestra su nombre y su mes '
      'abierto', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      const BarraLateral(activo: null, empresa: empresaDePrueba),
    );

    // Assert
    expect(find.text('EMPRESA'), findsOneWidget);
    expect(find.text('Empresa Demo'), findsOneWidget);
    expect(find.text('Octubre 2026'), findsOneWidget);
    expect(find.text('ABIERTO'), findsOneWidget);
  });

  testWidgets('la barra con los 12 meses cerrados muestra la empresa sin mes '
      'abierto', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      BarraLateral(activo: null, empresa: empresaCon(mesAbierto: null)),
    );

    // Assert
    expect(find.text('Empresa Demo'), findsOneWidget);
    expect(find.text('ABIERTO'), findsNothing);
  });

  testWidgets('la barra sin empresa elegida no muestra la empresa', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert
    expect(find.text('EMPRESA'), findsNothing);
  });

  testWidgets('la barra sin destino activo no marca ninguno', (tester) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert
    for (final destino in Destino.values) {
      expect(_estaSeleccionado(tester, destino), isFalse);
    }
    expect(_marcaActiva, findsNothing);
  });

  testWidgets('la barra con la sesión muestra al pie el correo y el rol en '
      'la empresa', (tester) async {
    // Arrange y Act
    await montarPantalla(tester, _barraConSesion);

    // Assert
    expect(find.text(_correo), findsOneWidget);
    expect(find.text('Analista de presupuesto'), findsOneWidget);
  });

  testWidgets('la barra sin el correo no muestra el usuario al pie', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert
    expect(find.byIcon(Symbols.person), findsNothing);
  });

  testWidgets('elegir «Cerrar sesión» en el menú del usuario avisa a la API '
      'y limpia la sesión', (tester) async {
    // Arrange
    final cliente = await montarPantalla(
      tester,
      _barraConSesion,
      respuestas: ejemplosAcceso,
    );

    // Act
    await tester.tap(find.text(_correo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    // Assert: el router, que sigue a la sesión, es el que lleva al login.
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '/auth/logout'));
    final contenedor = ProviderScope.containerOf(
      tester.element(find.byType(BarraLateral)),
    );
    expect(contenedor.read(sesionProvider), isNull);
  });
}
