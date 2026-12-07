import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/cuentas/datos/ejemplos_cuentas.dart';
import 'package:maat_presupuesto/features/reglas/aplicacion/reglas_provider.dart';
import 'package:maat_presupuesto/features/reglas/datos/ejemplos_reglas.dart';

void main() {
  test('las reglas del ejercicio juntan las versiones de cada gasto', () async {
    // Arrange: los ejemplos responden en las rutas de la API.
    final contenedor = ProviderContainer.test(
      overrides: [
        clienteHttpProvider.overrideWithValue(
          ClienteHttpFalso(ejemplosReglas),
        ),
      ],
    );
    const ejercicio = (empresaId: idEmpresaDemo, anio: anioDemo);

    // Act
    final datos = await contenedor.read(
      reglasDelEjercicioProvider(ejercicio).future,
    );

    // Assert: una regla por genérico y cuenta (D42), en el orden de la API.
    expect(
      [
        for (final regla in datos.reglas)
          (regla.clave, regla.versiones.length, regla.vigentes.length),
      ],
      [('CC-1910/5201', 2, 2), ('CC-1910/5203', 2, 1), ('CC-1920/5204', 1, 1)],
    );
    expect(datos.nombresDeBases, {
      'base-metros': 'Metros cuadrados',
      'base-usuarios': 'Usuarios de sistemas',
    });
  });
  test('las opciones de la regla nueva traen los genéricos activos y las '
      'cuentas que se reparten', () async {
    // Arrange
    final contenedor = ProviderContainer.test(
      overrides: [
        clienteHttpProvider.overrideWithValue(
          ClienteHttpFalso({...ejemplosReglas, ...ejemplosCuentas}),
        ),
      ],
    );

    // Act
    final opciones = await contenedor.read(
      opcionesDeLaReglaNuevaProvider(idEmpresaDemo).future,
    );

    // Assert
    expect(opciones.genericos, {
      'CC-1910': 'Servicios Generales',
      'CC-1920': 'Nube compartida',
    });
    expect(opciones.cuentas.keys, [
      '5101',
      '5201',
      '5202',
      '5203',
      '5204',
      '6101',
    ]);
  });
}
