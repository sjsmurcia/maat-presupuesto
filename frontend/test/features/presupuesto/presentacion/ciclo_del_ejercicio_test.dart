import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ciclo_del_ejercicio.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/presentacion/pantalla_presupuesto.dart';

import '../../../core/montar_pantalla.dart';
import '../respuestas_de_prueba.dart';

const _rutaDeLosEjercicios = '/empresas/emp-demo/ejercicios';
const _rutaDeAprobar = '$rutaDelEjercicio/aprobar';
const _crear = 'Crear el ejercicio 2026';
const _aprobar = 'Aprobar el presupuesto';

/// La empresa demo antes de que exista el ejercicio de este año (D61).
EmpresaElegida _sinEjercicio({Set<String> permisos = permisosDelAnalista}) =>
    EmpresaElegida(
      id: 'emp-demo',
      nombre: 'Empresa Demo',
      rol: 'Analista de presupuesto',
      permisos: permisos,
      areas: null,
      ejercicioActual: null,
      mesAbierto: null,
      estadoPresupuesto: null,
    );

/// `GET /empresas` después de crear el ejercicio: ya lo trae como actual.
const List<Map<String, Object?>> _empresasConElEjercicio = [
  {
    'id': 'emp-demo',
    'nombre': 'Empresa Demo',
    'rol': {'codigo': 'analista', 'nombre': 'Analista de presupuesto'},
    'permisos': ['presupuesto.ver', 'presupuesto.editar'],
    'areas': null,
    'ejercicio_actual': 2026,
    'mes_abierto': 1,
    'estado_presupuesto': 'BORRADOR',
  },
];

const Map<String, Object?> _ejercicioCreado = {
  'id': 'ej-2026',
  'anio': 2026,
  'estado': 'BORRADOR',
  'ultimo_mes_cerrado': 0,
};

/// Monta el presupuesto con el reloj en 2026 y la vista en borrador.
Future<ClienteHttpFalso> _montar(
  WidgetTester tester, {
  Map<String, Object?> cambios = const {},
  EmpresaElegida empresa = empresaDePrueba,
}) async {
  final cliente = await montarPantalla(
    tester,
    ProviderScope(
      overrides: [anioDeHoyProvider.overrideWithValue(2026)],
      child: const PantallaPresupuesto(),
    ),
    respuestas: {
      ...ejemplosPresupuesto,
      rutaDeLaVista: vistaCon(estado: 'BORRADOR'),
      '/empresas': _empresasConElEjercicio,
      _rutaDeLosEjercicios: _ejercicioCreado,
      _rutaDeAprobar: {..._ejercicioCreado, 'estado': 'APROBADO'},
      ...cambios,
    },
    empresa: empresa,
  );
  await tester.pumpAndSettle();
  return cliente;
}

/// Toca la acción y, en su diálogo, el verbo que confirma.
Future<void> _tocarYConfirmar(
  WidgetTester tester,
  String accion,
  String verbo,
) async {
  await tester.tap(find.text(accion));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: find.byType(Dialog), matching: find.text(verbo)),
  );
  await tester.pumpAndSettle();
}

VoidCallback? _alTocar(WidgetTester tester, String texto) => tester
    .widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(texto),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    )
    .onPressed;

void main() {
  testWidgets(
    'sin ejercicio, crearlo manda el año de hoy y muestra su presupuesto',
    (tester) async {
      // Arrange
      final cliente = await _montar(tester, empresa: _sinEjercicio());

      // Act
      await _tocarYConfirmar(tester, _crear, 'Crear el ejercicio');

      // Assert: la sesión toma el ejercicio que trae GET /empresas (D61).
      expect(cliente.enviados.single.ruta, _rutaDeLosEjercicios);
      expect(cliente.enviados.single.cuerpo, {'anio': 2026});
      expect(find.text('Presupuesto 2026'), findsOneWidget);
    },
  );

  testWidgets(
    'sin ejercicio y sin presupuesto.editar, crearlo se ve atenuado',
    (tester) async {
      // Arrange y Act
      await _montar(
        tester,
        empresa: _sinEjercicio(permisos: {'presupuesto.ver'}),
      );

      // Assert: nunca se esconde (D52).
      expect(_alTocar(tester, _crear), isNull);
    },
  );

  testWidgets('crear un ejercicio que ya existe muestra el mensaje de la API', (
    tester,
  ) async {
    // Arrange
    await _montar(
      tester,
      empresa: _sinEjercicio(),
      cambios: {
        _rutaDeLosEjercicios: const ErrorDeApi(
          409,
          'Ya existe el ejercicio 2026',
        ),
      },
    );

    // Act
    await _tocarYConfirmar(tester, _crear, 'Crear el ejercicio');

    // Assert: el diálogo sigue abierto con el rechazo.
    expect(find.text('Ya existe el ejercicio 2026'), findsOneWidget);
  });

  testWidgets('aprobar el borrador lo manda y vuelve a pedir la vista', (
    tester,
  ) async {
    // Arrange
    final cliente = await _montar(tester);

    // Act
    await _tocarYConfirmar(tester, _aprobar, 'Aprobar');

    // Assert
    expect(cliente.enviados.single.ruta, _rutaDeAprobar);
    expect(cliente.leidas.where((ruta) => ruta == rutaDeLaVista).length, 2);
  });

  testWidgets(
    'aprobar sin los períodos muestra el mensaje de la API tal cual',
    (tester) async {
      // Arrange
      const mensaje =
          'No se puede aprobar el ejercicio 2026. Tiene que haber al menos un '
          'período';
      await _montar(
        tester,
        cambios: {_rutaDeAprobar: const ErrorDeApi(422, mensaje)},
      );

      // Act
      await _tocarYConfirmar(tester, _aprobar, 'Aprobar');

      // Assert
      expect(find.text(mensaje), findsOneWidget);
    },
  );

  testWidgets('aprobar pregunta antes, porque el original ya no se edita', (
    tester,
  ) async {
    // Arrange
    await _montar(tester);

    // Act
    await tester.tap(find.text(_aprobar));
    await tester.pumpAndSettle();

    // Assert (D31)
    expect(
      find.text(
        'Se aprueba completo, una vez al año. Desde ahí el original ya no se '
        'edita: lo que cambie entra como ajuste presupuestario, y los '
        'períodos quedan fijos.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sin presupuesto.aprobar, aprobar se ve atenuado', (
    tester,
  ) async {
    // Arrange y Act
    await _montar(
      tester,
      empresa: empresaCon(permisos: {'presupuesto.ver', 'presupuesto.editar'}),
    );

    // Assert
    expect(_alTocar(tester, _aprobar), isNull);
  });

  testWidgets('el ejercicio aprobado ya no ofrece aprobar', (tester) async {
    // Arrange y Act
    await _montar(tester, cambios: {rutaDeLaVista: vistaCon()});

    // Assert
    expect(find.text(_aprobar), findsNothing);
  });
}
