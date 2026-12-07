import 'dart:typed_data';

import 'package:decimal/decimal.dart';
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
            'cuenta': '5204',
            'descripcion': 'Nube y correo compartidos',
            'area_id': 'a0000000-0000-0000-0000-000000000003',
            'generico': 'CC-1920',
            'montos': List.filled(12, '45000.00'),
            'total': '540000.00',
          },
        ],
      }),
    );

    // Act
    final lineas = await api.listarLineas(empresaId: 'emp-1', anio: 2026);

    // Assert
    expect(lineas.map((linea) => linea.descripcion), [
      'Nube y correo compartidos',
    ]);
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
    expect(
      vista.lineas.map((l) => l.linea.id),
      List.generate(9, (i) => 'lin-${i + 1}'),
    );
  });

  test('nombresDeAreas pide el catálogo de áreas y da el nombre de cada una '
      'por su id', () async {
    // Arrange
    final api = PresupuestoApi(
      ClienteHttpFalso({
        '/empresas/emp-1/areas': [
          {
            'id': 'a0000000-0000-0000-0000-000000000001',
            'codigo': 'ADM',
            'nombre': 'Administración',
            'area_superior_id': null,
            'activa': true,
          },
          {
            'id': 'a0000000-0000-0000-0000-000000000004',
            'codigo': 'CON',
            'nombre': 'Contabilidad',
            'area_superior_id': 'a0000000-0000-0000-0000-000000000001',
            'activa': true,
          },
        ],
      }),
    );

    // Act
    final nombres = await api.nombresDeAreas('emp-1');

    // Assert
    expect(nombres, {
      'a0000000-0000-0000-0000-000000000001': 'Administración',
      'a0000000-0000-0000-0000-000000000004': 'Contabilidad',
    });
  });

  group('importar líneas', () {
    final archivo = (nombre: 'lineas.xlsx', bytes: Uint8List(0));

    test('descargarPlantilla pide la plantilla del ejercicio y da sus '
        'bytes', () async {
      // Arrange
      final api = PresupuestoApi(
        ClienteHttpFalso({
          '$_ruta/plantilla': [0x50, 0x4B],
        }),
      );

      // Act
      final bytes = await api.descargarPlantilla(
        empresaId: 'emp-1',
        anio: 2026,
      );

      // Assert
      expect(bytes, [0x50, 0x4B]);
    });

    test('verVistaPreviaDeLineas sube el archivo y lee cuántas líneas, su '
        'total y los errores', () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '$_ruta/vista-previa': {
          'lineas': 2,
          'total': '1036200.00',
          'errores': [
            {'fila': 3, 'mensaje': 'La cuenta 9999 no existe'},
          ],
        },
      });

      // Act
      final vista = await PresupuestoApi(cliente).verVistaPreviaDeLineas(
        empresaId: 'emp-1',
        anio: 2026,
        archivo: archivo,
      );

      // Assert
      expect(cliente.enviados.single.cuerpo, {'archivo': 'lineas.xlsx'});
      expect(vista.lineas, 2);
      expect(vista.total, Decimal.parse('1036200.00'));
      expect(vista.errores.single.fila, 3);
      expect(vista.errores.single.mensaje, 'La cuenta 9999 no existe');
    });

    test('importarLineas sube el archivo a la ruta que lo agrega', () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '$_ruta/archivo': {'lineas': 2, 'total': '1036200.00'},
      });

      // Act
      await PresupuestoApi(cliente).importarLineas(
        empresaId: 'emp-1',
        anio: 2026,
        archivo: archivo,
      );

      // Assert
      final enviado = cliente.enviados.single;
      expect(enviado.ruta, '$_ruta/archivo');
      expect(enviado.cuerpo, {'archivo': 'lineas.xlsx'});
    });
  });
}
