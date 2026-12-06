import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ajustes_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/presupuesto_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/revisar_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';

import '../respuestas_de_prueba.dart';

const EjercicioDeLosAjustes _ejercicio = (empresaId: 'emp-demo', anio: 2026);
const _rutaDelPendiente = '$rutaDeLosAjustes/aj-3';

/// Los ejemplos, con las rutas de revisar el ajuste pendiente. El falso
/// guarda el mapa: un test lo cambia para ver qué se vuelve a pedir.
Map<String, Object?> _respuestas() => {
  ...ejemplosPresupuesto,
  for (final accion in ['aprobar', 'rechazar', 'anular'])
    '$_rutaDelPendiente/$accion': null,
};

ProviderContainer _contenedor(ClienteHttpFalso cliente) {
  // Sin quien lo escuche, el provider se descarta en medio del envío.
  return ProviderContainer.test(
    overrides: [clienteHttpProvider.overrideWithValue(cliente)],
  )..listen(revisarAjusteProvider, (_, _) {});
}

void main() {
  test('aprobar envía el POST del ajuste y vuelve a pedir la lista', () async {
    // Arrange
    final respuestas = _respuestas();
    final cliente = ClienteHttpFalso(respuestas);
    final contenedor = _contenedor(cliente)
      ..listen(ajustesProvider(_ejercicio), (_, _) {});
    await contenedor.read(ajustesProvider(_ejercicio).future);
    respuestas[rutaDeLosAjustes] = const <Object?>[];

    // Act
    await contenedor
        .read(revisarAjusteProvider.notifier)
        .aprobar(_ejercicio, 'aj-3');

    // Assert
    expect(cliente.enviados, [
      (metodo: 'POST', ruta: '$_rutaDelPendiente/aprobar', cuerpo: null),
    ]);
    expect(await contenedor.read(ajustesProvider(_ejercicio).future), isEmpty);
    expect(contenedor.read(revisarAjusteProvider), isA<SinRevisar>());
  });

  test('aprobar vuelve a pedir la vista, porque cambia el vigente', () async {
    // Arrange
    final respuestas = _respuestas();
    final contenedor = _contenedor(ClienteHttpFalso(respuestas))
      ..listen(presupuestoProvider(_ejercicio), (_, _) {});
    await contenedor.read(presupuestoProvider(_ejercicio).future);
    respuestas[rutaDeLaVista] = vistaCon(lineas: [], cuentas: []);

    // Act
    await contenedor
        .read(revisarAjusteProvider.notifier)
        .aprobar(_ejercicio, 'aj-3');

    // Assert: la vista nueva, sin líneas.
    final presupuesto = await contenedor.read(
      presupuestoProvider(_ejercicio).future,
    );
    expect(presupuesto.vista.lineas, isEmpty);
  });

  test('rechazar envía su motivo a la ruta del ajuste', () async {
    // Arrange
    final cliente = ClienteHttpFalso(_respuestas());

    // Act
    await _contenedor(cliente)
        .read(revisarAjusteProvider.notifier)
        .rechazar(_ejercicio, 'aj-3', motivo: 'Falta la cotización');

    // Assert: el registro compara el mapa por identidad, así que el
    // cuerpo se revisa aparte.
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_rutaDelPendiente/rechazar');
    expect(enviado.cuerpo, {'motivo': 'Falta la cotización'});
  });

  test('anular envía su motivo a la ruta del ajuste', () async {
    // Arrange
    final cliente = ClienteHttpFalso(_respuestas());

    // Act
    await _contenedor(cliente)
        .read(revisarAjusteProvider.notifier)
        .anular(_ejercicio, 'aj-3', motivo: 'Se registró dos veces');

    // Assert: el registro compara el mapa por identidad, así que el
    // cuerpo se revisa aparte.
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_rutaDelPendiente/anular');
    expect(enviado.cuerpo, {'motivo': 'Se registró dos veces'});
  });

  test('un rechazo de la API guarda su mensaje tal cual', () async {
    // Arrange: los cuatro ojos los decide la API (D116).
    const mensaje = 'Quien registró el ajuste no lo puede aprobar ni rechazar';
    final contenedor = _contenedor(
      ClienteHttpFalso({
        ..._respuestas(),
        '$_rutaDelPendiente/aprobar': const ErrorDeApi(403, mensaje),
      }),
    );

    // Act
    await contenedor
        .read(revisarAjusteProvider.notifier)
        .aprobar(_ejercicio, 'aj-3');

    // Assert
    expect(
      contenedor.read(revisarAjusteProvider),
      isA<RevisionRechazada>().having((r) => r.mensaje, 'mensaje', mensaje),
    );
  });

  test(
    'revisar dos veces mientras va en camino lo envía una sola vez',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso(_respuestas());
      final revision = _contenedor(
        cliente,
      ).read(revisarAjusteProvider.notifier);

      // Act: el segundo toque llega antes de que responda la API.
      await Future.wait([
        revision.aprobar(_ejercicio, 'aj-3'),
        revision.rechazar(_ejercicio, 'aj-3', motivo: 'Falta la cotización'),
      ]);

      // Assert
      expect(cliente.enviados, hasLength(1));
    },
  );
}
