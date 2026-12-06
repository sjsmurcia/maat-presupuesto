import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/guardar_version_provider.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/datos/regla.dart';
import 'package:maat_presupuesto/features/reglas/datos/version_nueva.dart';

import '../cliente_que_rechaza.dart';

const _ruta = '/empresas/emp-1/ejercicios/2026/reglas';
const EjercicioDeLaEmpresa _ejercicio = (empresaId: 'emp-1', anio: 2026);
const _version = VersionNueva(
  generico: 'CC-1910',
  cuenta: '5203',
  mesDesde: 10,
  fijos: [],
  pedazos: [Pedazo(porcentaje: '90', centro: 'CC-1000')],
);

ProviderContainer _contenedor(ClienteHttpFalso cliente) =>
    ProviderContainer.test(
      overrides: [clienteHttpProvider.overrideWithValue(cliente)],
    );

void main() {
  test('guardar envía la versión con POST y no deja error', () async {
    // Arrange
    final cliente = ClienteHttpFalso({_ruta: <Object?>[]});
    final contenedor = _contenedor(cliente);
    final guardar = contenedor.read(guardarVersionProvider.notifier);
    contenedor.listen(guardarVersionProvider, (_, _) {});

    // Act
    final seGuardo = await guardar.guardar(_ejercicio, _version);

    // Assert
    expect(seGuardo, isTrue);
    expect(contenedor.read(guardarVersionProvider), isNull);
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', _ruta));
    expect(enviado.cuerpo, _version.aJson());
  });

  test('un rechazo de validar_regla queda con su mensaje tal cual', () async {
    // Arrange
    const mensaje = 'Los porcentajes tienen que sumar 100 y suman 90';
    final contenedor = _contenedor(
      ClienteQueRechaza({_ruta: <Object?>[]}, const ErrorDeApi(422, mensaje)),
    );
    final guardar = contenedor.read(guardarVersionProvider.notifier);
    contenedor.listen(guardarVersionProvider, (_, _) {});

    // Act
    final seGuardo = await guardar.guardar(_ejercicio, _version);

    // Assert
    expect(seGuardo, isFalse);
    expect(contenedor.read(guardarVersionProvider), mensaje);
  });
}
