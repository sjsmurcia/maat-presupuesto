import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/cerrar_mes.dart';
import 'package:maat_presupuesto/features/cierre/aplicacion/vista_del_mes.dart';

const MesDelCierre _octubre = (empresa: 'emp-demo', anio: 2026, mes: 10);
final _sinConexion = Exception('sin conexión');

/// El falso que, al cerrar, falla sin mensaje de la API, como dio cuando no
/// hay red.
class _SinConexion extends ClienteHttpFalso {
  _SinConexion() : super(const {});

  @override
  Future<Object?> enviar(String ruta, {Object? cuerpo}) async =>
      throw _sinConexion;
}

void main() {
  test(
    'un fallo sin mensaje de la API al cerrar deja cerrar de nuevo',
    () async {
      // Arrange: se escucha para que el autoDispose no lo descarte
      final contenedor = ProviderContainer.test(
        overrides: [clienteHttpProvider.overrideWithValue(_SinConexion())],
      )..listen(cerrarMesProvider, (_, _) {});

      // Act
      final cierre = contenedor
          .read(cerrarMesProvider.notifier)
          .cerrar(_octubre);

      // Assert
      await expectLater(cierre, throwsA(same(_sinConexion)));
      expect(contenedor.read(cerrarMesProvider), isNull);
    },
  );
}
