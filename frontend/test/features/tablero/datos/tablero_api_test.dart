import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/tablero/datos/ejemplos_tablero.dart';
import 'package:maat_presupuesto/features/tablero/datos/tablero_api.dart';

const ConsultaDelTablero _octubre = (empresa: 'emp-demo', anio: 2026, mes: 10);

const _sinAprobar =
    'El presupuesto de 2026 no está aprobado: el tablero se ve desde que se '
    'aprueba';

void main() {
  test('rutaDelTablero lleva la empresa, el ejercicio y el mes', () {
    // Arrange, Act y Assert
    expect(
      rutaDelTablero(_octubre),
      '/empresas/emp-demo/ejercicios/2026/meses/10/tablero',
    );
  });

  test('obtener lee el tablero que responde la ruta del mes', () async {
    // Arrange
    final api = TableroApi(ClienteHttpFalso(ejemplosTablero));

    // Act
    final tablero = await api.obtener(_octubre);

    // Assert
    expect(tablero.areas.single.nombre, 'Tecnología');
  });

  test('obtener deja subir el rechazo de la API con su mensaje (D108)', () {
    // Arrange
    final api = TableroApi(
      ClienteHttpFalso({
        rutaDelTablero(_octubre): const ErrorDeApi(409, _sinAprobar),
      }),
    );

    // Act y Assert
    expect(
      api.obtener(_octubre),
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
