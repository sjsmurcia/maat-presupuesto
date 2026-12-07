import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/arbol/ordenar_en_arbol.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/area_nueva.dart';
import 'package:maat_presupuesto/features/centros/presentacion/dialogo_de_area_nueva.dart';

import '../../../core/widgets/montar.dart';

const _verbo = 'Agregar el área';
const _nota =
    'Las áreas son un árbol aparte del de centros: los totales suben por '
    'aquí. El código ya no cambia después: con él la nombran las plantillas.';

/// Las áreas de la demo, en su árbol.
final List<EnArbol<Area>> _areas = ordenarEnArbol(
  [for (final json in areasDemo) Area.desdeJson(json)],
  clave: (area) => area.id,
  superior: (area) => area.areaSuperiorId,
);

/// Abre el diálogo con [agregar] y devuelve lo que da al cerrarse.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  Future<void> Function(AreaNueva area)? agregar,
}) async {
  late Future<bool> agregada;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => agregada = agregarAreaConDialogo(
          context,
          areas: _areas,
          agregar: agregar ?? (_) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return agregada;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  final campo = find.descendant(
    of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
    matching: find.byType(TextField),
  );
  await tester.enterText(campo, texto);
  await tester.pump();
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('empieza vacía, en el primer nivel, con la nota de los dos '
      'árboles y del código', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    for (final texto in [
      'Nueva área',
      'Ninguna: va en el primer nivel',
      _nota,
    ]) {
      expect(find.text(texto), findsOneWidget);
    }
    expect(_opacidadDelVerbo(tester), 0.45);
  });

  for (final (caso, codigo, nombre, opacidad) in [
    ('sin código', ' ', 'Jurídico', 0.45),
    ('sin nombre', 'JUR', ' ', 0.45),
    ('con código y nombre', 'JUR', 'Jurídico', 1.0),
  ]) {
    testWidgets('$caso, el verbo se ve a $opacidad', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _escribir(tester, 'Código', codigo);
      await _escribir(tester, 'Nombre', nombre);

      // Assert
      expect(_opacidadDelVerbo(tester), opacidad);
    });
  }

  testWidgets('agrega el área con lo elegido, sin espacios a los lados, '
      'cierra y da true', (tester) async {
    // Arrange
    final agregadas = <Map<String, Object?>>[];
    final agregada = await _abrir(
      tester,
      agregar: (area) async => agregadas.add(area.aJson()),
    );
    await _escribir(tester, 'Código', ' JUR ');
    await _escribir(tester, 'Nombre', 'Jurídico ');
    await _tocar(tester, find.text('Ninguna: va en el primer nivel'));
    await _tocar(tester, find.text('ADM · Administración').last);

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(agregadas, [
      {
        'codigo': 'JUR',
        'nombre': 'Jurídico',
        'area_superior_id': 'a0000000-0000-0000-0000-000000000001',
      },
    ]);
    expect(await agregada, isTrue);
  });

  testWidgets('sin área superior va en el primer nivel', (tester) async {
    // Arrange
    final agregadas = <AreaNueva>[];
    await _abrir(tester, agregar: (area) async => agregadas.add(area));
    await _escribir(tester, 'Código', 'JUR');
    await _escribir(tester, 'Nombre', 'Jurídico');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(agregadas.single.areaSuperiorId, isNull);
  });

  testWidgets('con «Cancelar» no agrega nada y da false', (tester) async {
    // Arrange
    final agregadas = <AreaNueva>[];
    final agregada = await _abrir(
      tester,
      agregar: (area) async => agregadas.add(area),
    );
    await _escribir(tester, 'Código', 'JUR');
    await _escribir(tester, 'Nombre', 'Jurídico');

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(agregadas, isEmpty);
    expect(await agregada, isFalse);
  });

  testWidgets('si la API la rechaza, su mensaje se lee en el diálogo y lo '
      'escrito se queda', (tester) async {
    // Arrange
    const mensaje = 'El área JUR ya existe';
    await _abrir(
      tester,
      agregar: (_) async => throw const ErrorDeApi(422, mensaje),
    );
    await _escribir(tester, 'Código', 'JUR');
    await _escribir(tester, 'Nombre', 'Jurídico');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Jurídico'), findsOneWidget);
  });
}
