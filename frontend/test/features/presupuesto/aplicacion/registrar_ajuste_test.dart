import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/ajustes_provider.dart';
import 'package:maat_presupuesto/features/presupuesto/aplicacion/registrar_ajuste.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ajustes_api.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';

import '../respuestas_de_prueba.dart';

const EjercicioDeLosAjustes _ejercicio = (empresaId: 'emp-demo', anio: 2026);

/// Un traslado como el del lienzo: de una línea y un mes a otra línea y
/// otro mes. Cada test cambia lo que prueba.
FormularioDeAjuste _formulario({
  String tipo = 'TRASLADO',
  String? desdeLinea = 'lin-4',
  int? desdeMes = 11,
  String? haciaLinea = 'lin-8',
  int? haciaMes = 12,
  String monto = '18,500.00',
  String motivo = 'La nube crece en diciembre',
}) => (
  tipo: tipo,
  desdeLinea: desdeLinea,
  desdeMes: desdeMes,
  haciaLinea: haciaLinea,
  haciaMes: haciaMes,
  monto: monto,
  motivo: motivo,
);

final Decimal _monto = Decimal.parse('18500');

ProviderContainer _contenedor(ClienteHttpFalso cliente) {
  // Sin quien lo escuche, el provider se descarta en medio del envío.
  return ProviderContainer.test(
    overrides: [clienteHttpProvider.overrideWithValue(cliente)],
  )..listen(registrarAjusteProvider, (_, _) {});
}

void main() {
  test('movimientosDelFormulario con un traslado baja desde una línea y sube '
      'en la otra', () {
    // Act
    final movimientos = movimientosDelFormulario(_formulario());

    // Assert: positivo sube y negativo baja, como los espera la API.
    expect(movimientos, [
      (lineaId: 'lin-4', mes: 11, monto: -_monto),
      (lineaId: 'lin-8', mes: 12, monto: _monto),
    ]);
  });

  for (final (tipo, esperado) in [
    ('AUMENTO', [(lineaId: 'lin-8', mes: 12, monto: _monto)]),
    ('REBAJA', [(lineaId: 'lin-4', mes: 11, monto: -_monto)]),
  ]) {
    test('movimientosDelFormulario con $tipo lleva solo su lado', () {
      // Act
      final movimientos = movimientosDelFormulario(_formulario(tipo: tipo));

      // Assert: el aumento solo recibe y la rebaja solo da.
      expect(movimientos, esperado);
    });
  }

  for (final (caso, formulario) in [
    ('sin la línea de donde sale', _formulario(desdeLinea: null)),
    ('sin el mes que recibe', _formulario(tipo: 'AUMENTO', haciaMes: null)),
    ('con un monto que no se lee', _formulario(monto: '1.2.3')),
    ('con el motivo en blanco', _formulario(motivo: '   ')),
  ]) {
    test('movimientosDelFormulario $caso da null', () {
      // Act y Assert: le falta algo al formulario y no se puede enviar.
      expect(movimientosDelFormulario(formulario), isNull);
    });
  }

  test('movimientosDelFormulario de una rebaja no pide la línea que '
      'recibe', () {
    // Act
    final movimientos = movimientosDelFormulario(
      _formulario(tipo: 'REBAJA', haciaLinea: null, haciaMes: null),
    );

    // Assert
    expect(movimientos, [(lineaId: 'lin-4', mes: 11, monto: -_monto)]);
  });

  test(
    'registrar con la API que lo acepta lo envía y queda registrado',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({rutaDeLosAjustes: const <Object?>[]});
      final contenedor = _contenedor(cliente);

      // Act
      await contenedor
          .read(registrarAjusteProvider.notifier)
          .registrar(_ejercicio, _formulario());

      // Assert
      expect(contenedor.read(registrarAjusteProvider), isA<AjusteRegistrado>());
      expect(cliente.enviados.single.cuerpo, {
        'tipo': 'TRASLADO',
        'motivo': 'La nube crece en diciembre',
        'movimientos': [
          {'linea_id': 'lin-4', 'mes': 11, 'monto': '-18500'},
          {'linea_id': 'lin-8', 'mes': 12, 'monto': '18500'},
        ],
      });
    },
  );

  test('registrar con la API que lo acepta vuelve a pedir la lista de los '
      'ajustes', () async {
    // Arrange: el falso responde lo mismo al GET y al POST de la ruta.
    final respuestas = <String, Object?>{rutaDeLosAjustes: const <Object?>[]};
    final contenedor = _contenedor(ClienteHttpFalso(respuestas))
      ..listen(ajustesProvider(_ejercicio), (_, _) {});
    await contenedor.read(ajustesProvider(_ejercicio).future);
    respuestas[rutaDeLosAjustes] = ejemplosPresupuesto[rutaDeLosAjustes];

    // Act
    await contenedor
        .read(registrarAjusteProvider.notifier)
        .registrar(_ejercicio, _formulario());

    // Assert: aj-1, aj-2 y aj-3, los de la API ahora.
    final ajustes = await contenedor.read(ajustesProvider(_ejercicio).future);
    expect(ajustes.map((a) => a.id), ['aj-1', 'aj-2', 'aj-3']);
  });

  test(
    'registrar con un rechazo de la API guarda su mensaje tal cual',
    () async {
      // Arrange
      const mensaje = 'Los movimientos de un ajuste son de una sola naturaleza';
      final contenedor = _contenedor(
        ClienteHttpFalso({rutaDeLosAjustes: const ErrorDeApi(422, mensaje)}),
      );

      // Act
      await contenedor
          .read(registrarAjusteProvider.notifier)
          .registrar(_ejercicio, _formulario());

      // Assert
      expect(
        contenedor.read(registrarAjusteProvider),
        isA<AjusteRechazado>().having((r) => r.mensaje, 'mensaje', mensaje),
      );
    },
  );

  test(
    'registrar dos veces mientras va en camino lo envía una sola vez',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({rutaDeLosAjustes: const <Object?>[]});
      final registro = _contenedor(
        cliente,
      ).read(registrarAjusteProvider.notifier);

      // Act: el segundo toque llega antes de que responda la API.
      await Future.wait([
        registro.registrar(_ejercicio, _formulario()),
        registro.registrar(_ejercicio, _formulario()),
      ]);

      // Assert
      expect(cliente.enviados, hasLength(1));
    },
  );

  test('registrar un formulario incompleto no envía nada', () async {
    // Arrange
    final cliente = ClienteHttpFalso({rutaDeLosAjustes: const <Object?>[]});
    final contenedor = _contenedor(cliente);

    // Act
    await contenedor
        .read(registrarAjusteProvider.notifier)
        .registrar(_ejercicio, _formulario(motivo: ''));

    // Assert
    expect(cliente.enviados, isEmpty);
    expect(contenedor.read(registrarAjusteProvider), isA<SinRegistrar>());
  });
}
