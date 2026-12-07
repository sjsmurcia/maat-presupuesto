import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/area.dart';
import 'package:maat_presupuesto/features/centros/datos/centro.dart';
import 'package:maat_presupuesto/features/centros/datos/datos_del_centro.dart';
import 'package:maat_presupuesto/features/centros/presentacion/dialogo_del_centro.dart';

import '../../../core/widgets/montar.dart';

const _verbo = 'Guardar centro';
const _notaDelTipo =
    'El tipo decide qué pasa con el real que cae aquí: se queda, se reparte '
    'con una regla o se queda centralizado por política.';
const _notaDelArea =
    'En un genérico, esta área es el dueño del gasto compartido. Cambiarla '
    'mueve el CeCo de área desde el mes abierto; los meses cerrados guardan '
    'el área que tenía.';

/// Los centros y las áreas de la demo.
final CatalogoDeCentros _catalogo = CatalogoDeCentros(
  centros: [for (final json in centrosDemo) Centro.desdeJson(json)],
  areas: [for (final json in areasDemo) Area.desdeJson(json)],
);

Centro _centro(String codigo) => _catalogo.centros
    .firstWhere((fila) => fila.elemento.codigo == codigo)
    .elemento;

/// Abre el diálogo de [centro] con [guardar] y devuelve lo que da al
/// cerrarse. Sin [centro], abre el CC-1920, «Nube compartida»: un genérico
/// de primer nivel en Tecnología.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  Centro? centro,
  Future<void> Function(DatosDelCentro datos)? guardar,
}) async {
  late Future<bool> guardado;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => guardado = editarCentroConDialogo(
          context,
          centro: centro ?? _centro('CC-1920'),
          catalogo: _catalogo,
          guardar: guardar ?? (_) async {},
        ),
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return guardado;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

/// El campo de texto del diálogo que lleva [rotulo].
Finder _campo(String rotulo) => find.descendant(
  of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
  matching: find.byType(TextField),
);

/// Abre la lista que muestra [actual] y elige [opcion]. Toca la lista y no
/// su texto, porque una pista no recibe el toque.
Future<void> _elegir(WidgetTester tester, String actual, String opcion) async {
  final lista = find.ancestor(
    of: find.text(actual),
    matching: find.byType(DropdownButton<String>),
  );
  await _tocar(tester, lista);
  await _tocar(tester, find.text(opcion).last);
}

double _opacidadDelVerbo(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(_verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  testWidgets('empieza con lo que el centro tiene hoy, y sin cambios el '
      'verbo se ve a 0.45', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    final tipo = tester.widget<SegmentedButton<String>>(
      find.byType(SegmentedButton<String>),
    );
    expect(tipo.selected, {'GENERICO'});
    for (final texto in [
      'Editar centro',
      'Ninguno: es una unidad de negocio',
      'Tecnología',
      _notaDelTipo,
      _notaDelArea,
    ]) {
      expect(find.text(texto), findsOneWidget);
    }
    expect(find.widgetWithText(TextField, 'Nube compartida'), findsOneWidget);
    expect(_opacidadDelVerbo(tester), 0.45);
  });

  testWidgets('un centro con superior empieza con él elegido', (
    tester,
  ) async {
    // Arrange y Act
    await _abrir(tester, centro: _centro('CC-1100'));

    // Assert
    expect(find.text('CC-1000 · Administración'), findsOneWidget);
    expect(find.text('Ninguno: es una unidad de negocio'), findsNothing);
  });

  testWidgets('el código se ve, pero no se escribe', (tester) async {
    // Arrange y Act
    await _abrir(tester);

    // Assert
    final codigo = tester.widget<TextField>(_campo('Código'));
    expect(codigo.controller!.text, 'CC-1920');
    expect(codigo.enabled, isFalse);
  });

  for (final (caso, cambio, opacidad) in [
    (
      'un nombre vacío',
      (WidgetTester t) => t.enterText(_campo('Nombre'), ' '),
      0.45,
    ),
    (
      'otro nombre',
      (WidgetTester t) => t.enterText(_campo('Nombre'), 'Nube'),
      1.0,
    ),
    (
      'otro superior',
      (WidgetTester t) => _elegir(
        t,
        'Ninguno: es una unidad de negocio',
        'CC-1600 · Tecnología',
      ),
      1.0,
    ),
    ('otro tipo', (WidgetTester t) => _tocar(t, find.text('Específico')), 1.0),
    (
      'otra área',
      (WidgetTester t) => _elegir(t, 'Tecnología', 'Comercial'),
      1.0,
    ),
  ]) {
    testWidgets('con $caso, el verbo se ve a $opacidad', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await cambio(tester);
      await tester.pump();

      // Assert
      expect(_opacidadDelVerbo(tester), opacidad);
    });
  }

  testWidgets('guarda todo lo que puede cambiar, sin espacios a los lados, '
      'cierra y da true', (tester) async {
    // Arrange
    final guardados = <Map<String, Object?>>[];
    final guardado = await _abrir(
      tester,
      guardar: (datos) async => guardados.add(datos.aJson()),
    );
    await tester.enterText(_campo('Nombre'), ' Nube y licencias ');
    await _elegir(
      tester,
      'Ninguno: es una unidad de negocio',
      'CC-1600 · Tecnología',
    );
    await _tocar(tester, find.text('Institucional'));
    await _elegir(tester, 'Tecnología', 'Contabilidad · Administración');

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(guardados, [
      {
        'nombre': 'Nube y licencias',
        'codigo_superior': 'CC-1600',
        'tipo': 'INSTITUCIONAL',
        'area_id': 'a0000000-0000-0000-0000-000000000004',
      },
    ]);
    expect(await guardado, isTrue);
  });

  testWidgets('de vuelta al primer nivel, el superior va en null', (
    tester,
  ) async {
    // Arrange
    final guardados = <DatosDelCentro>[];
    await _abrir(tester, guardar: (datos) async => guardados.add(datos));
    await _elegir(
      tester,
      'Ninguno: es una unidad de negocio',
      'CC-1600 · Tecnología',
    );
    await _elegir(
      tester,
      'CC-1600 · Tecnología',
      'Ninguno: es una unidad de negocio',
    );
    await tester.enterText(_campo('Nombre'), 'Nube');
    await tester.pump();

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(guardados.single.codigoSuperior, isNull);
  });

  testWidgets('con «Cancelar» no guarda nada y da false', (tester) async {
    // Arrange
    final guardados = <DatosDelCentro>[];
    final guardado = await _abrir(
      tester,
      guardar: (datos) async => guardados.add(datos),
    );
    await tester.enterText(_campo('Nombre'), 'Nube');
    await tester.pump();

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(guardados, isEmpty);
    expect(await guardado, isFalse);
  });

  testWidgets('si la API lo rechaza, su mensaje se lee en el diálogo y lo '
      'escrito se queda', (tester) async {
    // Arrange
    const mensaje = 'No tienes permiso para editar el catálogo.';
    await _abrir(
      tester,
      guardar: (_) async => throw const ErrorDeApi(403, mensaje),
    );
    await tester.enterText(_campo('Nombre'), 'Nube');
    await tester.pump();

    // Act
    await _tocar(tester, find.text(_verbo));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Nube'), findsOneWidget);
  });

  group('un centro nuevo', () {
    /// Abre el diálogo de un centro nuevo con [agregar] y devuelve lo que
    /// da al cerrarse.
    Future<Future<bool>> abrirUnoNuevo(
      WidgetTester tester, {
      Future<void> Function(String codigo, DatosDelCentro datos)? agregar,
    }) async {
      late Future<bool> agregado;
      await montar(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => agregado = agregarCentroConDialogo(
              context,
              catalogo: _catalogo,
              agregar: agregar ?? (_, _) async {},
            ),
            child: const Text('Abrir'),
          ),
        ),
      );
      await _tocar(tester, find.text('Abrir'));
      return agregado;
    }

    testWidgets('empieza vacío y específico, con el código para escribir', (
      tester,
    ) async {
      // Arrange y Act
      await abrirUnoNuevo(tester);

      // Assert
      final tipo = tester.widget<SegmentedButton<String>>(
        find.byType(SegmentedButton<String>),
      );
      expect(tipo.selected, {'ESPECIFICO'});
      expect(find.text('Nuevo centro'), findsOneWidget);
      expect(find.text('Elige su área'), findsOneWidget);
      expect(tester.widget<TextField>(_campo('Código')).enabled, isTrue);
    });

    for (final (caso, codigo, nombre, area, opacidad) in [
      ('sin código', ' ', 'Licencias', 'Tecnología', 0.45),
      ('sin nombre', 'CC-1930', ' ', 'Tecnología', 0.45),
      ('sin área', 'CC-1930', 'Licencias', null, 0.45),
      ('con código, nombre y área', 'CC-1930', 'Licencias', 'Tecnología', 1.0),
    ]) {
      testWidgets('$caso, el verbo se ve a $opacidad', (tester) async {
        // Arrange
        await abrirUnoNuevo(tester);

        // Act
        await tester.enterText(_campo('Código'), codigo);
        await tester.enterText(_campo('Nombre'), nombre);
        if (area != null) await _elegir(tester, 'Elige su área', area);
        await tester.pump();

        // Assert
        final verbo = tester.widget<Opacity>(
          find.ancestor(
            of: find.text('Agregar el centro'),
            matching: find.byType(Opacity),
          ),
        );
        expect(verbo.opacity, opacidad);
      });
    }

    testWidgets('agrega el centro con su código y lo elegido, sin espacios '
        'a los lados, cierra y da true', (tester) async {
      // Arrange
      final agregados = <(String, Map<String, Object?>)>[];
      final agregado = await abrirUnoNuevo(
        tester,
        agregar: (codigo, datos) async =>
            agregados.add((codigo, datos.aJson())),
      );
      await tester.enterText(_campo('Código'), ' CC-1930 ');
      await tester.enterText(_campo('Nombre'), 'Licencias de software ');
      await _elegir(
        tester,
        'Ninguno: es una unidad de negocio',
        'CC-1600 · Tecnología',
      );
      await _elegir(tester, 'Elige su área', 'Tecnología');

      // Act
      await _tocar(tester, find.text('Agregar el centro'));

      // Assert
      final (codigo, datos) = agregados.single;
      expect(codigo, 'CC-1930');
      expect(datos, {
        'nombre': 'Licencias de software',
        'codigo_superior': 'CC-1600',
        'tipo': 'ESPECIFICO',
        'area_id': 'a0000000-0000-0000-0000-000000000003',
      });
      expect(await agregado, isTrue);
    });
  });
}
