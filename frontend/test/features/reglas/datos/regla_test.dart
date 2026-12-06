import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/reglas/datos/base_de_reparto.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';

/// Una versión reemplazada con un fijo y los dos pedazos que puede haber:
/// entero a un centro y por algunos destinos de una base (D43 y D80).
const Map<String, Object?> _json = {
  'id': 'rg-1',
  'generico': 'CC-1910',
  'cuenta': '5203',
  'mes_desde': 3,
  'creada_por': 'analista@ejemplo.test',
  'creada_en': '2026-03-02T15:00:00+00:00',
  'reemplazada_en': '2026-03-09T15:00:00+00:00',
  'fijos': [
    {'centro': 'CC-1990', 'monto': '15000.50'},
  ],
  'pedazos': [
    {'porcentaje': '33.33', 'centro': 'CC-1000'},
    {
      'porcentaje': '66.67',
      'base_id': 'base-1',
      'toda_la_base': false,
      'destinos': ['CC-1100', 'CC-1600'],
    },
  ],
};

void main() {
  test('desdeJson lee la versión con su mes, quién la creó y cuándo', () {
    // Act
    final version = VersionDeRegla.desdeJson(_json);

    // Assert
    expect(
      (version.id, version.generico, version.cuenta, version.mesDesde),
      ('rg-1', 'CC-1910', '5203', 3),
    );
    expect(version.creadaPor, 'analista@ejemplo.test');
    expect(version.creadaEn, DateTime.utc(2026, 3, 2, 15));
    expect(version.reemplazadaEn, DateTime.utc(2026, 3, 9, 15));
    expect(version.estaReemplazada, isTrue);
  });

  test('desdeJson lee el monto fijo como Decimal, sin perder centavos', () {
    // Act
    final fijo = VersionDeRegla.desdeJson(_json).fijos.single;

    // Assert
    expect((fijo.centro, fijo.monto), ('CC-1990', Decimal.parse('15000.50')));
  });

  test('desdeJson lee un pedazo entero a un centro y otro por una base', () {
    // Act
    final [entero, porBase] = VersionDeRegla.desdeJson(_json).pedazos;

    // Assert: el porcentaje queda como llegó, con sus decimales.
    expect(
      (entero.porcentaje, entero.centro, entero.baseId),
      ('33.33', 'CC-1000', null),
    );
    expect(
      (porBase.porcentaje, porBase.baseId, porBase.todaLaBase),
      ('66.67', 'base-1', false),
    );
    expect(porBase.destinos, ['CC-1100', 'CC-1600']);
  });

  test('desdeJson de una versión vigente no la da por reemplazada', () {
    // Act
    final version = VersionDeRegla.desdeJson({
      ..._json,
      'reemplazada_en': null,
    });

    // Assert
    expect(version.estaReemplazada, isFalse);
  });

  test('BaseDeReparto.desdeJson lee su id y su nombre', () {
    // Act
    final base = BaseDeReparto.desdeJson({
      'id': 'base-1',
      'nombre': 'Metros cuadrados',
      'versiones': <Object?>[],
    });

    // Assert
    expect((base.id, base.nombre), ('base-1', 'Metros cuadrados'));
  });
}
