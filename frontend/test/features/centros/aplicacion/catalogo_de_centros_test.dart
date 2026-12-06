import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/centros/aplicacion/catalogo_de_centros.dart';
import 'package:maat_presupuesto/features/centros/datos/ejemplos_centros.dart';

Future<CatalogoDeCentros> _leer(Map<String, Object?> respuestas) {
  final contenedor = ProviderContainer.test(
    overrides: [
      clienteHttpProvider.overrideWithValue(ClienteHttpFalso(respuestas)),
    ],
  );
  return contenedor
      .listen(catalogoDeCentrosProvider('emp-demo').future, (_, _) {})
      .read();
}

void main() {
  test('los centros de los ejemplos salen en árbol, con su nivel', () async {
    // Act
    final catalogo = await _leer(ejemplosCentros);

    // Assert: Contabilidad cuelga de Administración
    expect(
      [for (final f in catalogo.centros) (f.elemento.codigo, f.nivel)].take(4),
      [('CB-0100', 0), ('CC-1000', 0), ('CC-1100', 1), ('CC-1600', 0)],
    );
  });

  test('las áreas de los ejemplos salen en su propio árbol', () async {
    // Act
    final catalogo = await _leer(ejemplosCentros);

    // Assert: Contabilidad es sub-área de Administración y Ventas, de Comercial
    expect(
      [for (final f in catalogo.areas) (f.elemento.codigo, f.nivel)],
      [
        ('ADM', 0),
        ('CON', 1),
        ('COM', 0),
        ('VTA', 1),
        ('TI', 0),
      ],
    );
  });

  test('el área responsable de un centro se lee por su nombre', () async {
    // Act
    final catalogo = await _leer(ejemplosCentros);

    // Assert
    expect(
      catalogo.nombreDeArea('a0000000-0000-0000-0000-000000000003'),
      'Tecnología',
    );
  });

  test('si la API de áreas falla, sube el ErrorDeApi con su mensaje', () {
    // Arrange
    final respuestas = {
      ...ejemplosCentros,
      '/empresas/emp-demo/areas': const ErrorDeApi(
        404,
        'No existe la empresa emp-demo',
      ),
    };

    // Act y Assert
    expect(
      _leer(respuestas),
      throwsA(
        isA<ErrorDeApi>().having(
          (e) => e.mensaje,
          'mensaje',
          'No existe la empresa emp-demo',
        ),
      ),
    );
  });
}
