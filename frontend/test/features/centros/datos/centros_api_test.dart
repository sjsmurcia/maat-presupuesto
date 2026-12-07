import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/datos/vista_previa_del_arbol.dart';

const _empresa = '/empresas/emp-1';

void main() {
  final archivo = (nombre: 'centros.xlsx', bytes: Uint8List(0));

  for (final arbol in Arbol.values) {
    test('descargarPlantilla pide la plantilla de ${arbol.name} y da sus '
        'bytes', () async {
      // Arrange
      final api = CentrosApi(
        ClienteHttpFalso({
          '$_empresa/${arbol.name}/plantilla': [0x50, 0x4B],
        }),
      );

      // Act
      final bytes = await api.descargarPlantilla('emp-1', arbol);

      // Assert
      expect(bytes, [0x50, 0x4B]);
    });
  }

  for (final (arbol, filas) in [
    (
      Arbol.centros,
      [
        {'codigo': 'CC-1000', 'tipo': 'INSTITUCIONAL'},
        {'codigo': 'CC-1100', 'tipo': 'ESPECIFICO'},
      ],
    ),
    (
      Arbol.areas,
      [
        {'codigo': 'A-01', 'superior': null},
        {'codigo': 'A-02', 'superior': 'A-01'},
      ],
    ),
  ]) {
    test('verVistaPrevia sube el archivo de ${arbol.name} y cuenta lo que '
        'entraría y los errores', () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '$_empresa/${arbol.name}/vista-previa': {
          arbol.name: filas,
          'errores': [
            {'fila': 3, 'mensaje': 'El superior X-9 no existe'},
          ],
        },
      });

      // Act
      final vista = await CentrosApi(
        cliente,
      ).verVistaPrevia('emp-1', arbol, archivo);

      // Assert
      expect(cliente.enviados.single.cuerpo, {'archivo': 'centros.xlsx'});
      expect(vista.cantidad, 2);
      expect(vista.errores.single.fila, 3);
      expect(vista.errores.single.mensaje, 'El superior X-9 no existe');
    });
  }

  for (final arbol in Arbol.values) {
    test('importar sube el archivo de ${arbol.name} a la ruta que lo '
        'agrega', () async {
      // Arrange
      final ruta = '$_empresa/${arbol.name}/archivo';
      final cliente = ClienteHttpFalso({ruta: <Object?>[]});

      // Act
      await CentrosApi(cliente).importar('emp-1', arbol, archivo);

      // Assert
      final enviado = cliente.enviados.single;
      expect(enviado.ruta, ruta);
      expect(enviado.cuerpo, {'archivo': 'centros.xlsx'});
    });
  }
}
