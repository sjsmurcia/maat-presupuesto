import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/widgets/piezas_del_dialogo.dart';
import 'package:maat_presupuesto/features/usuarios/datos/definicion_de_rol.dart';
import 'package:maat_presupuesto/features/usuarios/datos/ejemplos_usuarios.dart';
import 'package:maat_presupuesto/features/usuarios/datos/permiso.dart';
import 'package:maat_presupuesto/features/usuarios/datos/rol.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/dialogo_de_rol_propio.dart';
import 'package:maat_presupuesto/features/usuarios/presentacion/explicacion_de_permisos.dart';

import '../../../core/widgets/montar.dart';

const _crear = 'Crear el rol';
const _guardar = 'Guardar el rol';
const _porAreas = 'Ve solo las áreas de su acceso';

final List<Permiso> _permisos = [
  for (final json in ejemplosUsuarios['/empresas/emp-demo/permisos']! as List)
    Permiso.desdeJson(json as Map<String, Object?>),
];

const _auditor = Rol(
  id: 'rol-auditor',
  codigo: 'auditor',
  nombre: 'Auditor',
  esSistema: false,
  porAreas: true,
  permisos: {'tablero.ver'},
);

/// Lo que manda el diálogo: el código, o null al editar, y la definición.
typedef _Envio = ({String? codigo, DefinicionDeRol definicion});

/// Abre el diálogo de [rol], o el de uno nuevo, y devuelve lo que da al
/// cerrarse. Cada envío queda en [envios]; con [rechazo], la API lo rechaza.
Future<Future<bool>> _abrir(
  WidgetTester tester, {
  Rol? rol,
  List<_Envio>? envios,
  ErrorDeApi? rechazo,
}) async {
  Future<void> enviar(String? codigo, DefinicionDeRol definicion) async {
    if (rechazo != null) throw rechazo;
    envios?.add((codigo: codigo, definicion: definicion));
  }

  late Future<bool> resultado;
  await montar(
    tester,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => resultado = switch (rol) {
          final Rol rol => editarRolConDialogo(
            context,
            rol: rol,
            permisos: _permisos,
            guardar: (definicion) => enviar(null, definicion),
          ),
          null => crearRolConDialogo(
            context,
            permisos: _permisos,
            crear: enviar,
          ),
        },
        child: const Text('Abrir'),
      ),
    ),
  );
  await _tocar(tester, find.text('Abrir'));
  return resultado;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Finder _campo(String rotulo) => find.descendant(
  of: find.widgetWithText(CampoDelDialogo, rotulo.toUpperCase()),
  matching: find.byType(TextField),
);

Finder _casilla(String texto) => find.widgetWithText(CheckboxListTile, texto);

Future<void> _escribir(WidgetTester tester, String rotulo, String texto) async {
  await tester.enterText(_campo(rotulo), texto);
  await tester.pump();
}

double _opacidadDe(WidgetTester tester, String verbo) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(verbo), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  for (final (caso, codigo, nombre, opacidad) in [
    ('sin código', '  ', 'Auditor', 0.45),
    ('sin nombre', 'auditor', '  ', 0.45),
    ('con código y nombre', 'auditor', 'Auditor', 1.0),
  ]) {
    testWidgets('uno nuevo $caso, el verbo se ve a $opacidad', (tester) async {
      // Arrange
      await _abrir(tester);

      // Act
      await _escribir(tester, 'Código', codigo);
      await _escribir(tester, 'Nombre', nombre);

      // Assert
      expect(_opacidadDe(tester, _crear), opacidad);
    });
  }

  testWidgets('crear manda el código y el nombre sin espacios, si es por '
      'áreas y los permisos marcados, cierra y da true', (tester) async {
    // Arrange
    final envios = <_Envio>[];
    final creado = await _abrir(tester, envios: envios);
    await _escribir(tester, 'Código', ' auditor ');
    await _escribir(tester, 'Nombre', ' Auditor ');
    await _tocar(tester, _casilla('Ver el tablero'));
    await _tocar(tester, _casilla('Ver el presupuesto'));
    await _tocar(tester, _casilla(_porAreas));

    // Act
    await _tocar(tester, find.text(_crear));

    // Assert
    final envio = envios.single;
    expect(envio.codigo, 'auditor');
    expect(envio.definicion.aJson(), {
      'nombre': 'Auditor',
      'por_areas': true,
      'permisos': ['presupuesto.ver', 'tablero.ver'],
    });
    expect(await creado, isTrue);
  });

  testWidgets('el permiso que lleva solo un rol del sistema no se ofrece', (
    tester,
  ) async {
    // Act
    await _abrir(tester);

    // Assert: empresas.crear es solo del Administrador (D135)
    expect(_casilla('Crear empresas'), findsNothing);
    expect(_casilla('Cerrar el mes'), findsOneWidget);
  });

  testWidgets('cada casilla dice qué deja hacer su permiso', (tester) async {
    // Act
    await _abrir(tester);

    // Assert
    for (final permiso in _permisos.where((p) => !p.esSoloDelSistema)) {
      expect(
        find.descendant(
          of: _casilla(permiso.nombre),
          matching: find.text(explicacionDelPermiso[permiso.codigo]!),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('la casilla de las áreas dice qué limita', (tester) async {
    // Act
    await _abrir(tester);

    // Assert
    expect(
      find.descendant(
        of: _casilla(_porAreas),
        matching: find.text(explicacionDePorAreas),
      ),
      findsOneWidget,
    );
  });

  testWidgets('editar abre con lo que tiene el rol y el código no se '
      'escribe', (tester) async {
    // Act
    await _abrir(tester, rol: _auditor);

    // Assert
    final codigo = tester.widget<TextField>(_campo('Código'));
    expect((codigo.controller!.text, codigo.enabled), ('auditor', false));
    expect(
      tester.widget<TextField>(_campo('Nombre')).controller!.text,
      'Auditor',
    );
    expect(
      tester.widget<CheckboxListTile>(_casilla('Ver el tablero')).value,
      isTrue,
    );
    expect(tester.widget<CheckboxListTile>(_casilla(_porAreas)).value, isTrue);
  });

  for (final (cambio, cambiar)
      in <(String, Future<void> Function(WidgetTester))>[
        ('un permiso nuevo', (t) => _tocar(t, _casilla('Cargar lo real'))),
        ('otro nombre', (t) => _escribir(t, 'Nombre', 'Auditora')),
      ]) {
    testWidgets('editar sin cambios atenúa el verbo, y $cambio lo '
        'enciende', (tester) async {
      // Arrange
      await _abrir(tester, rol: _auditor);
      final sinCambios = _opacidadDe(tester, _guardar);

      // Act
      await cambiar(tester);

      // Assert
      expect((sinCambios, _opacidadDe(tester, _guardar)), (0.45, 1.0));
    });
  }

  testWidgets('guardar manda la definición sin el código, con el permiso '
      'que se quitó y el que se puso', (tester) async {
    // Arrange
    final envios = <_Envio>[];
    await _abrir(tester, rol: _auditor, envios: envios);
    await _tocar(tester, _casilla('Ver el tablero'));
    await _tocar(tester, _casilla('Cargar lo real'));

    // Act
    await _tocar(tester, find.text(_guardar));

    // Assert
    expect(envios.single.codigo, isNull);
    expect(envios.single.definicion.aJson(), {
      'nombre': 'Auditor',
      'por_areas': true,
      'permisos': ['real.cargar'],
    });
  });

  testWidgets('con «Cancelar» no manda nada y da false', (tester) async {
    // Arrange
    final envios = <_Envio>[];
    final guardado = await _abrir(tester, rol: _auditor, envios: envios);
    await _tocar(tester, _casilla('Cargar lo real'));

    // Act
    await _tocar(tester, find.text('Cancelar'));

    // Assert
    expect(envios, isEmpty);
    expect(await guardado, isFalse);
  });

  testWidgets('si la API lo rechaza, su mensaje se lee en el diálogo, que '
      'sigue abierto', (tester) async {
    // Arrange
    const mensaje =
        'El rol Auditor lo tiene 1 usuario: cámbiale el rol antes de cambiar '
        'si es por áreas';
    await _abrir(
      tester,
      rol: _auditor,
      rechazo: const ErrorDeApi(409, mensaje),
    );
    await _tocar(tester, _casilla(_porAreas));

    // Act
    await _tocar(tester, find.text(_guardar));

    // Assert
    expect(find.text(mensaje), findsOneWidget);
    expect(find.text(_guardar), findsOneWidget);
  });
}
