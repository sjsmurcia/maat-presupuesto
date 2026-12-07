import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/dialogo_de_cambiar_contrasena.dart';

import '../../../core/widgets/montar.dart';

const _verbo = 'Cambiar la contraseña';
const _nota =
    'Al cambiarla se cierran tus sesiones en otros navegadores y equipos. '
    'La de este navegador sigue abierta.';
const _noCoinciden = 'La contraseña nueva y su repetición no coinciden.';
const _actual = 'la-de-hoy';
const _nueva = 'una-contraseña-nueva';

typedef _Envio = ({String actual, String nueva});

/// Abre el diálogo con [cambiar] y devuelve lo que da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  CambiarContrasena? cambiar,
}) async {
  late Future<bool> cambiada;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => cambiada = cambiarContrasenaConDialogo(
          context,
          cambiar: cambiar ?? ({required actual, required nueva}) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return cambiada;
}

/// Un `cambiar` que anota lo que recibe en [envios].
CambiarContrasena _anotarEn(List<_Envio> envios) =>
    ({required actual, required nueva}) async =>
        envios.add((actual: actual, nueva: nueva));

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Finder _campo(String rotulo) => find.descendant(
  of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
  matching: find.byType(TextField),
);

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  await tester.enterText(_campo(rotulo), texto);
  await tester.pump();
}

Future<void> _llenar(
  WidgetTester tester, {
  String actual = _actual,
  String nueva = _nueva,
  String repetida = _nueva,
}) async {
  await _escribir(tester, 'Contraseña actual', actual);
  await _escribir(tester, 'Contraseña nueva', nueva);
  await _escribir(tester, 'Repite la nueva', repetida);
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('empieza vacío, con los tres campos, la nota de las sesiones y '
      'el verbo atenuado', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    for (final texto in [
      'Cambiar contraseña',
      'CONTRASEÑA ACTUAL',
      'CONTRASEÑA NUEVA',
      'REPITE LA NUEVA',
      _nota,
    ]) {
      expect(find.text(texto), findsOneWidget);
    }
    expect(find.text(_noCoinciden), findsNothing);
    expect(_opacidadDelVerbo(tester), 0.45);
  });

  testWidgets('los tres campos ocultan lo que se escribe y le dicen al '
      'gestor cuál es la actual y cuál la nueva', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    final campos = tester.widgetList<TextField>(find.byType(TextField));
    expect([for (final campo in campos) campo.obscureText], [true, true, true]);
    expect(
      [for (final campo in campos) campo.autofillHints],
      [
        [AutofillHints.password],
        [AutofillHints.newPassword],
        [AutofillHints.newPassword],
      ],
    );
  });

  for (final (caso, actual, repetida, opacidad) in [
    ('sin la actual', '', _nueva, 0.45),
    ('con la repetición a medias', _actual, 'una-contra', 0.45),
    ('con la repetición distinta', _actual, 'otra-contraseña-nueva', 0.45),
    ('con todo escrito y la repetición igual', _actual, _nueva, 1.0),
  ]) {
    testWidgets('$caso, el verbo se ve a $opacidad', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _llenar(tester, actual: actual, repetida: repetida);

      // Assert
      expect(_opacidadDelVerbo(tester), opacidad);
    });
  }

  for (final (caso, repetida, avisos) in [
    ('va igual que la nueva, aunque a medias, no avisa', 'una-contra', 0),
    ('se desvía de la nueva, avisa', 'una-x', 1),
    ('es más larga que la nueva, avisa', '${_nueva}x', 1),
  ]) {
    testWidgets('si la repetición $caso que no coinciden', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _llenar(tester, repetida: repetida);

      // Assert
      expect(find.text(_noCoinciden), findsNWidgets(avisos));
    });
  }

  testWidgets('manda la actual y la nueva tal cual, con sus espacios, cierra '
      'y da true', (tester) async {
    // Arrange
    final envios = <_Envio>[];
    final cambiada = await _abrir(tester, cambiar: _anotarEn(envios));
    await _llenar(
      tester,
      actual: ' $_actual ',
      nueva: ' $_nueva',
      repetida: ' $_nueva',
    );

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(envios, [(actual: ' $_actual ', nueva: ' $_nueva')]);
    expect(find.text('Cambiar contraseña'), findsNothing);
    expect(await cambiada, isTrue);
  });

  testWidgets('un rechazo de la API se ve en el diálogo, que sigue abierto '
      'con lo escrito', (tester) async {
    // Arrange
    const mensaje =
        'La contraseña actual no es la correcta. Revísala y vuelve a '
        'intentarlo.';
    await _abrir(
      tester,
      cambiar: ({required actual, required nueva}) async =>
          throw const ErrorDeApi(422, mensaje),
    );
    await _llenar(tester);

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(
      tester.widget<TextField>(_campo('Contraseña nueva')).controller!.text,
      _nueva,
    );
    expect(_opacidadDelVerbo(tester), 1.0);
  });

  testWidgets('con «Cancelar» no manda nada y da false', (tester) async {
    // Arrange
    final envios = <_Envio>[];
    final cambiada = await _abrir(tester, cambiar: _anotarEn(envios));
    await _llenar(tester);

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(envios, isEmpty);
    expect(await cambiada, isFalse);
  });
}
