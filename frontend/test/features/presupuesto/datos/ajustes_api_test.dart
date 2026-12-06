import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';

import '../respuestas_de_prueba.dart';

const EjercicioDeLosAjustes _ejercicio = (empresaId: 'emp-demo', anio: 2026);

/// Un falso que responde lo mismo a cada ruta del ajuste: la API devuelve el
/// ajuste, que la pantalla no lee porque vuelve a pedir la lista.
ClienteHttpFalso _falso() => ClienteHttpFalso({
  rutaDeLosAjustes: const <Object?>[],
  for (final accion in ['aprobar', 'rechazar', 'anular'])
    '$rutaDeLosAjustes/aj-3/$accion': const <String, Object?>{},
});

void main() {
  test('listar pide los ajustes del ejercicio y los da en su orden', () async {
    // Arrange
    final api = AjustesApi(ClienteHttpFalso(ejemplosPresupuesto));

    // Act
    final ajustes = await api.listar(_ejercicio);

    // Assert: en el orden en que se registraron (D115).
    expect(ajustes.map((ajuste) => ajuste.id), ['aj-1', 'aj-2', 'aj-3']);
  });

  test('registrar envía el tipo, el motivo y cada movimiento con su monto '
      'como texto', () async {
    // Arrange
    final cliente = _falso();

    // Act
    await AjustesApi(cliente).registrar(
      _ejercicio,
      tipo: 'TRASLADO',
      motivo: motivoDelTraslado,
      movimientos: [
        (lineaId: 'lin-4', mes: 12, monto: Decimal.parse('-10000.50')),
        (lineaId: 'lin-8', mes: 12, monto: Decimal.parse('10000.50')),
      ],
    );

    // Assert: el dinero viaja como texto, nunca como double (D4).
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', rutaDeLosAjustes));
    expect(enviado.cuerpo, {
      'tipo': 'TRASLADO',
      'motivo': motivoDelTraslado,
      'movimientos': [
        {'linea_id': 'lin-4', 'mes': 12, 'monto': '-10000.5'},
        {'linea_id': 'lin-8', 'mes': 12, 'monto': '10000.5'},
      ],
    });
  });

  test('aprobar envía un POST sin cuerpo a la ruta del ajuste', () async {
    // Arrange
    final cliente = _falso();

    // Act
    await AjustesApi(cliente).aprobar(_ejercicio, 'aj-3');

    // Assert
    final enviado = cliente.enviados.single;
    expect(
      (enviado.metodo, enviado.ruta, enviado.cuerpo),
      (
        'POST',
        '$rutaDeLosAjustes/aj-3/aprobar',
        null,
      ),
    );
  });

  for (final accion in ['rechazar', 'anular']) {
    test('$accion envía su motivo a la ruta del ajuste', () async {
      // Arrange
      final cliente = _falso();
      final api = AjustesApi(cliente);
      final enviar = {'rechazar': api.rechazar, 'anular': api.anular}[accion]!;

      // Act
      await enviar(_ejercicio, 'aj-3', motivo: 'La tarifa no subió');

      // Assert: el rechazo y la anulación llevan su motivo (D115 y D116).
      final enviado = cliente.enviados.single;
      expect(
        (enviado.metodo, enviado.ruta),
        (
          'POST',
          '$rutaDeLosAjustes/aj-3/$accion',
        ),
      );
      expect(enviado.cuerpo, {'motivo': 'La tarifa no subió'});
    });
  }

  test('aprobar con un rechazo de la API lo deja subir tal cual', () {
    // Arrange
    final api = AjustesApi(
      ClienteHttpFalso({
        '$rutaDeLosAjustes/aj-3/aprobar': const ErrorDeApi(
          403,
          'Quien registró el ajuste no lo puede aprobar ni rechazar',
        ),
      }),
    );

    // Act
    final pedido = api.aprobar(_ejercicio, 'aj-3');

    // Assert: los cuatro ojos los decide la API (D116).
    expect(
      pedido,
      throwsA(
        isA<ErrorDeApi>().having(
          (error) => error.mensaje,
          'mensaje',
          'Quien registró el ajuste no lo puede aprobar ni rechazar',
        ),
      ),
    );
  });
}
