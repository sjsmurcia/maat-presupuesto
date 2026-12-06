import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/cuentas/aplicacion/catalogo_de_cuentas.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';

Future<List<(String, int)>> _leer(Map<String, Object?> respuestas) async {
  final contenedor = ProviderContainer.test(
    overrides: [
      clienteHttpProvider.overrideWithValue(ClienteHttpFalso(respuestas)),
    ],
  );
  final lectura = contenedor.listen(
    catalogoDeCuentasProvider('emp-demo').future,
    (_, _) {},
  );
  return [
    for (final fila in await lectura.read()) (fila.elemento.codigo, fila.nivel),
  ];
}

void main() {
  test(
    'el catálogo de los ejemplos sale en árbol, cada cuenta con su nivel',
    () async {
      // Act
      final filas = await _leer(ejemplosCuentas);

      // Assert
      expect(filas, [
        ('1', 0),
        ('1101', 1),
        ('2', 0),
        ('2101', 1),
        ('4', 0),
        ('4101', 1),
        ('5', 0),
        ('5101', 1),
        ('5201', 1),
        ('5202', 1),
        ('5203', 1),
        ('5204', 1),
        ('5299', 1),
        ('6', 0),
        ('6101', 1),
      ]);
    },
  );

  test('si la API responde un error, sube el ErrorDeApi con su mensaje', () {
    // Arrange
    const error = ErrorDeApi(404, 'No existe la empresa emp-demo');

    // Act y Assert
    expect(
      _leer({'/empresas/emp-demo/cuentas': error}),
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
