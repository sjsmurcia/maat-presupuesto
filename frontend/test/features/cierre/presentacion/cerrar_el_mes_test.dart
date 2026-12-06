import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/core/widgets/maat_banner.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/pantalla_cierre.dart';

import '../../../core/montar_pantalla.dart';

final String _octubre = rutaDelCierre(idEmpresaDemo, anioDemo, mesAbiertoDemo);
const _boton = 'Cerrar octubre 2026';
const _verbo = 'Cerrar octubre';

/// Octubre como lo da la API una vez cerrado.
final Map<String, Object?> _octubreCerrado = {
  ...ejemplosCierre[_octubre]! as Map<String, Object?>,
  'cerrado': true,
};

/// El falso responde lo mismo al GET y al POST de una ruta: cada test
/// cambia la respuesta de octubre después de cargar su vista previa.
Future<(ClienteHttpFalso, Map<String, Object?>)> _montar(
  WidgetTester tester, {
  EmpresaElegida empresa = empresaDePrueba,
  Map<String, Object?> cambios = const {},
  ClienteHttpFalso Function(Map<String, Object?>) crearCliente =
      ClienteHttpFalso.new,
}) async {
  final respuestas = {...ejemplosCierre, ...cambios};
  final cliente = await montarPantalla(
    tester,
    const PantallaCierre(),
    respuestas: respuestas,
    empresa: empresa,
    crearCliente: crearCliente,
  );
  await tester.pumpAndSettle();
  return (cliente, respuestas);
}

/// El falso con el cierre en camino hasta que el test complete
/// [_enCamino]: las lecturas responden enseguida.
class _ConElCierreEnCamino extends ClienteHttpFalso {
  _ConElCierreEnCamino(super._respuestas, this._enCamino);

  final Completer<void> _enCamino;

  @override
  Future<Object?> enviar(String ruta, {Object? cuerpo}) async {
    final respuesta = await super.enviar(ruta, cuerpo: cuerpo);
    await _enCamino.future;
    return respuesta;
  }
}

Future<void> _cerrarY(WidgetTester tester, String respuesta) async {
  await tester.tap(find.text(_boton));
  await tester.pumpAndSettle();
  await tester.tap(find.text(respuesta));
  await tester.pumpAndSettle();
}

Finder get _botonCerrar => find.ancestor(
  of: find.text(_boton),
  matching: find.byWidgetPredicate((widget) => widget is FilledButton),
);

void main() {
  testWidgets('cerrar con permiso envía el POST a la ruta del mes y muestra '
      'octubre cerrado', (tester) async {
    // Arrange: después del POST, la API da la foto de octubre cerrada.
    final (cliente, respuestas) = await _montar(tester);
    respuestas[_octubre] = _octubreCerrado;

    // Act
    await _cerrarY(tester, _verbo);

    // Assert
    expect(cliente.enviados, [(metodo: 'POST', ruta: _octubre, cuerpo: null)]);
    expect(find.text('Octubre 2026 quedó cerrado.'), findsOneWidget);
    expect(find.text('OCTUBRE 2026 · CERRADO'), findsOneWidget);
    expect(find.text('Foto del cierre'), findsOneWidget);
    expect(find.text(_boton), findsNothing);
  });

  testWidgets('mientras el cierre va en camino, «Cerrar» se ve a 0.45 y no '
      'se manda otro', (tester) async {
    // Arrange
    final enCamino = Completer<void>();
    final (cliente, _) = await _montar(
      tester,
      crearCliente: (respuestas) => _ConElCierreEnCamino(respuestas, enCamino),
    );
    await _cerrarY(tester, _verbo);

    // Act: el botón y, si se abriera, el verbo del diálogo
    await tester.tap(find.text(_boton));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(_verbo).last);
    await tester.pumpAndSettle();

    // Assert
    final opacidad = tester.widget<Opacity>(
      find.ancestor(of: _botonCerrar, matching: find.byType(Opacity)).first,
    );
    expect(opacidad.opacity, 0.45);
    expect(cliente.enviados, [(metodo: 'POST', ruta: _octubre, cuerpo: null)]);
    enCamino.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('un mes que la API ya da cerrado no ofrece cerrarlo, aunque la '
      'sesión lo tenga abierto', (tester) async {
    // Arrange: otro usuario cerró octubre; la sesión sigue con el 10.
    final cambios = {_octubre: _octubreCerrado};

    // Act
    await _montar(tester, cambios: cambios);

    // Assert
    expect(find.textContaining('Cerrar'), findsNothing);
    expect(find.textContaining('Octubre 2026 está cerrado.'), findsOneWidget);
    expect(find.text('Foto del cierre'), findsOneWidget);
  });

  testWidgets('confirmar cuando el botón ya no está en pantalla no envía '
      'nada', (tester) async {
    // Arrange: con el diálogo abierto, la pantalla pasa a septiembre y el
    // botón de octubre se desmonta.
    final (cliente, _) = await _montar(tester);
    await tester.tap(find.text(_boton));
    await tester.pumpAndSettle();
    final pantalla = tester.element(find.byType(PantallaCierre));
    ProviderScope.containerOf(pantalla).read(mesElegidoProvider.notifier).mes =
        mesAbiertoDemo - 1;
    await tester.pumpAndSettle();

    // Act
    await tester.tap(find.text(_verbo));
    await tester.pumpAndSettle();

    // Assert
    expect(tester.takeException(), isNull);
    expect(cliente.enviados, isEmpty);
  });

  testWidgets('cancelar el diálogo no envía nada', (tester) async {
    // Arrange
    final (cliente, _) = await _montar(tester);

    // Act
    await _cerrarY(tester, 'Cancelar');

    // Assert
    expect(cliente.enviados, isEmpty);
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
  });

  testWidgets('un 409 se muestra con su mensaje en un aviso de bloqueo', (
    tester,
  ) async {
    // Arrange
    const mensaje = 'Carga lo real del mes antes de cerrarlo';
    final (_, respuestas) = await _montar(tester);
    respuestas[_octubre] = const ErrorDeApi(409, mensaje);

    // Act
    await _cerrarY(tester, _verbo);

    // Assert
    final aviso = tester.widget<MaatBanner>(
      find.ancestor(of: find.text(mensaje), matching: find.byType(MaatBanner)),
    );
    expect(aviso.tono, TonoDeBanner.bloqueo);
    expect(find.text('OCTUBRE 2026 · ABIERTO'), findsOneWidget);
  });

  testWidgets('sin cierre.ejecutar el botón se ve atenuado y no se toca', (
    tester,
  ) async {
    // Arrange y Act
    final permisos = {...permisosDelAnalista}..remove('cierre.ejecutar');
    await _montar(tester, empresa: empresaCon(permisos: permisos));

    // Assert
    final opacidad = tester.widget<Opacity>(
      find.ancestor(of: _botonCerrar, matching: find.byType(Opacity)).first,
    );
    expect(opacidad.opacity, 0.45);
    expect(tester.widget<FilledButton>(_botonCerrar).onPressed, isNull);
  });
}
