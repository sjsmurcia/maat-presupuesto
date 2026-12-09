import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/reportes/datos/ejemplos_reportes.dart';
import 'package:maat_presupuesto/features/reportes/datos/reportes_api.dart';

const ConsultaDelReporte _octubre = (
  empresa: 'emp-demo',
  anio: 2026,
  mes: 10,
  areaId: null,
);

const _sinAprobar =
    'El presupuesto de 2026 no está aprobado: los reportes se ven desde que '
    'se aprueba';

void main() {
  test('rutaDeLaEjecucion sin área lleva la empresa, el ejercicio y el '
      'mes', () {
    // Arrange, Act y Assert
    expect(
      rutaDeLaEjecucion(_octubre),
      '/empresas/emp-demo/ejercicios/2026/meses/10/reportes/ejecucion-por-area',
    );
  });

  test('rutaDeLaEjecucion con un área la pide por area_id', () {
    // Arrange
    const consulta = (empresa: 'emp-demo', anio: 2026, mes: 3, areaId: 'a-1');

    // Act
    final ruta = rutaDeLaEjecucion(consulta);

    // Assert
    expect(
      ruta,
      '/empresas/emp-demo/ejercicios/2026/meses/3/reportes/ejecucion-por-area'
      '?area_id=a-1',
    );
  });

  test('obtenerLaEjecucion lee lo que responde la ruta', () async {
    // Arrange
    final api = ReportesApi(ClienteHttpFalso(ejemplosReportes));

    // Act
    final reporte = await api.obtenerLaEjecucion(_octubre);

    // Assert
    expect(reporte.areas.single.nombre, 'Tecnología');
  });

  test('obtenerLaEjecucion deja subir el rechazo de la API con su mensaje '
      '(D108)', () {
    // Arrange
    final api = ReportesApi(
      ClienteHttpFalso({
        rutaDeLaEjecucion(_octubre): const ErrorDeApi(409, _sinAprobar),
      }),
    );

    // Act y Assert
    expect(
      api.obtenerLaEjecucion(_octubre),
      throwsA(
        isA<ErrorDeApi>().having(
          (error) => error.mensaje,
          'mensaje',
          _sinAprobar,
        ),
      ),
    );
  });
}
