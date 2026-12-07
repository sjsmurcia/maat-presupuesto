import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/barra_lateral.dart';
import 'package:maat_presupuesto/app/destinos.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/core/tema/tokens_maat.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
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

double _ancho(WidgetTester tester) =>
    tester.getSize(find.byType(BarraLateral)).width;

Future<void> _colapsar(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Colapsar menú'));
  await tester.pump();
}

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

  testWidgets('la barra del analista muestra los ocho destinos', (
    tester,
  ) async {
    // Arrange y Act
    await montar(
      tester,
      const BarraLateral(activo: null, empresa: empresaDePrueba),
    );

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
      await montar(
        tester,
        BarraLateral(activo: activo, empresa: empresaDePrueba),
      );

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

  for (final (caso, empresa) in [
    ('sin empresa elegida', null),
    (
      'sin usuarios.editar',
      empresaCon(permisos: {...permisosDelAnalista}..remove('usuarios.editar')),
    ),
  ]) {
    testWidgets('la barra $caso no muestra Usuarios, Roles ni su grupo', (
      tester,
    ) async {
      // Arrange y Act
      await montar(tester, BarraLateral(activo: null, empresa: empresa));

      // Assert
      expect(_item(Destino.usuarios.titulo), findsNothing);
      expect(_item(Destino.roles.titulo), findsNothing);
      expect(find.text('ADMINISTRACIÓN'), findsNothing);
      expect(_item(Destino.cuentas.titulo), findsOneWidget);
    });
  }

  testWidgets('la barra con usuarios.editar muestra Usuarios en '
      'Administración, al final', (tester) async {
    // Arrange y Act
    await montar(
      tester,
      const BarraLateral(activo: null, empresa: empresaDePrueba),
    );

    // Assert
    final grupo = tester.getTopLeft(find.text('ADMINISTRACIÓN')).dy;
    final usuarios = tester.getTopLeft(_item(Destino.usuarios.titulo)).dy;
    final catalogos = tester.getTopLeft(find.text('CATÁLOGOS')).dy;
    expect(catalogos, lessThan(grupo));
    expect(grupo, lessThan(usuarios));
  });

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
    await montar(
      tester,
      const BarraLateral(activo: null, empresa: empresaDePrueba),
    );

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

  testWidgets('la barra al montarse está expandida, de 236 px', (
    tester,
  ) async {
    // Arrange y Act
    await montar(tester, const BarraLateral(activo: null));

    // Assert
    expect(_ancho(tester), 236);
    expect(find.byTooltip('Colapsar menú'), findsOneWidget);
  });

  testWidgets('tocar «Colapsar menú» deja la barra de 60 px con solo los '
      'íconos y el título de cada destino en su tooltip', (tester) async {
    // Arrange
    await montar(
      tester,
      const BarraLateral(activo: null, empresa: empresaDePrueba),
    );

    // Act
    await _colapsar(tester);

    // Assert
    expect(_ancho(tester), 60);
    for (final destino in Destino.values) {
      expect(find.text(destino.titulo), findsNothing);
      expect(find.byTooltip(destino.titulo), findsOneWidget);
    }
    expect(find.text('Maat'), findsNothing);
    expect(find.text('CONTROL'), findsNothing);
    expect(find.text('Empresa Demo'), findsNothing);
  });

  testWidgets('la barra colapsada sigue marcando solo el destino activo', (
    tester,
  ) async {
    // Arrange
    await montar(
      tester,
      const BarraLateral(activo: Destino.presupuesto, empresa: empresaDePrueba),
    );

    // Act
    await _colapsar(tester);

    // Assert: colapsado, el `Semantics` del ítem envuelve su tooltip.
    for (final destino in Destino.values) {
      final item = find.ancestor(
        of: find.byTooltip(destino.titulo),
        matching: find.byType(Semantics),
      );
      final semantica = tester.widget<Semantics>(item.first);
      expect(semantica.properties.selected, destino == Destino.presupuesto);
    }
    expect(_marcaActiva, findsOneWidget);
  });

  testWidgets('la barra colapsada deja al usuario solo con el ícono y con '
      'su menú', (tester) async {
    // Arrange
    await montarPantalla(tester, _barraConSesion);

    // Act
    await _colapsar(tester);
    await tester.tap(find.byIcon(Symbols.person));
    await tester.pumpAndSettle();

    // Assert
    expect(find.text(_correo), findsNothing);
    expect(find.text('Analista de presupuesto'), findsNothing);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });

  testWidgets('tocar «Expandir menú» devuelve la barra de 236 px con los '
      'títulos', (tester) async {
    // Arrange
    await montar(tester, const BarraLateral(activo: null));
    await _colapsar(tester);

    // Act
    await tester.tap(find.byTooltip('Expandir menú'));
    await tester.pump();

    // Assert
    expect(_ancho(tester), 236);
    expect(find.text(Destino.tablero.titulo), findsOneWidget);
    expect(find.byTooltip('Colapsar menú'), findsOneWidget);
  });

  testWidgets('elegir «Cambiar contraseña» en el menú del usuario abre el '
      'diálogo, manda las dos a la API y confirma', (tester) async {
    // Arrange
    final cliente = await montarPantalla(
      tester,
      _barraConSesion,
      respuestas: ejemplosAcceso,
    );
    await tester.tap(find.text(_correo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambiar contraseña'));
    await tester.pumpAndSettle();
    for (final (rotulo, texto) in [
      ('CONTRASEÑA ACTUAL', 'la-de-hoy'),
      ('CONTRASEÑA NUEVA', 'una-contraseña-nueva'),
      ('REPITE LA NUEVA', 'una-contraseña-nueva'),
    ]) {
      await tester.enterText(_campoDelDialogo(rotulo), texto);
    }
    await tester.pump();

    // Act
    await tester.tap(find.text('Cambiar la contraseña'));
    await tester.pumpAndSettle();

    // Assert
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '/auth/password'));
    expect(enviado.cuerpo, {
      'actual': 'la-de-hoy',
      'nueva': 'una-contraseña-nueva',
    });
    expect(find.text('Listo: cambiaste tu contraseña.'), findsOneWidget);
  });
}

/// El campo de texto de un diálogo con ese rótulo.
Finder _campoDelDialogo(String rotulo) => find.descendant(
  of: find.widgetWithText(CampoDelDialogo, rotulo),
  matching: find.byType(TextField),
);
