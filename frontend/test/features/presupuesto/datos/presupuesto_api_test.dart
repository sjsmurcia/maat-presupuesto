import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/ejemplos_presupuesto.dart';
import 'package:maat_presupuesto/features/presupuesto/datos/presupuesto_api.dart';

const _ruta = '/empresas/emp-1/ejercicios/2026/lineas';

void main() {
  test('listarLineas pide las líneas del ejercicio y las devuelve', () async {
    // Arrange
    final api = PresupuestoApi(
      ClienteHttpFalso({
        _ruta: [
          {
            'id': 'lin-1',
            'cuenta': '6205',
            'descripcion': 'Licencias de diseño',
            'area_id': 'area-ti',
            'generico': null,
            'montos': List.filled(12, '5000.00'),
            'total': '60000.00',
          },
        ],
      }),
    );

    // Act
    final lineas = await api.listarLineas(empresaId: 'emp-1', anio: 2026);

    // Assert
    expect(lineas.map((linea) => linea.descripcion), ['Licencias de diseño']);
  });

  test('listarLineas con un error de la API lo deja subir tal cual', () {
    // Arrange
    final api = PresupuestoApi(
      ClienteHttpFalso({
        _ruta: const ErrorDeApi(404, 'No existe el ejercicio 2026'),
      }),
    );

    // Act
    final pedido = api.listarLineas(empresaId: 'emp-1', anio: 2026);

    // Assert: la pantalla muestra el mensaje de la API sin cambiarlo.
    expect(
      pedido,
      throwsA(
        isA<ErrorDeApi>().having(
          (error) => error.mensaje,
          'mensaje',
          'No existe el ejercicio 2026',
        ),
      ),
    );
  });

  test('verPresupuesto pide la vista del ejercicio y la lee', () async {
    // Arrange
    final api = PresupuestoApi(ClienteHttpFalso(ejemplosPresupuesto));

    // Act
    final vista = await api.verPresupuesto(empresaId: 'emp-demo', anio: 2026);

    // Assert
    expect(vista.lineas.map((l) => l.linea.id), ['lin-1', 'lin-2', 'lin-3']);
  });
}
