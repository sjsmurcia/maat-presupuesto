import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/centros/datos/centros_api.dart';
import 'package:maat_presupuesto/features/centros/datos/datos_del_centro.dart';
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

  for (final (caso, superior) in [
    ('con su superior', 'CC-1000'),
    ('en el primer nivel', null),
  ]) {
    test('cambiarCentro manda todo lo que puede cambiar, $caso, a la ruta '
        'de su código', () async {
      // Arrange
      final cliente = ClienteHttpFalso({'$_empresa/centros/CC-1920': null});
      final datos = DatosDelCentro(
        nombre: 'Licencias de software',
        codigoSuperior: superior,
        tipo: 'GENERICO',
        areaId: 'area-ti',
      );

      // Act
      await CentrosApi(cliente).cambiarCentro('emp-1', 'CC-1920', datos);

      // Assert
      final enviado = cliente.enviados.single;
      expect(enviado.metodo, 'PATCH');
      expect(enviado.cuerpo, {
        'nombre': 'Licencias de software',
        'codigo_superior': superior,
        'tipo': 'GENERICO',
        'area_id': 'area-ti',
      });
    });
  }

  test('inactivarCentro lo pide a la ruta de su código, sin cuerpo', () async {
    // Arrange
    const ruta = '$_empresa/centros/CC-1920/inactivar';
    final cliente = ClienteHttpFalso({ruta: null});

    // Act
    await CentrosApi(cliente).inactivarCentro('emp-1', 'CC-1920');

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'POST');
    expect(enviado.ruta, ruta);
    expect(enviado.cuerpo, isNull);
  });

  test('un código con un carácter de URL va codificado en la ruta', () async {
    // Arrange
    const ruta = '$_empresa/centros/CC%2F19/inactivar';
    final cliente = ClienteHttpFalso({ruta: null});

    // Act
    await CentrosApi(cliente).inactivarCentro('emp-1', 'CC/19');

    // Assert
    expect(cliente.enviados.single.ruta, ruta);
  });

  test('renombrarArea manda solo el nombre nuevo a la ruta de su id', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_empresa/areas/area-ti': null});

    // Act
    await CentrosApi(
      cliente,
    ).renombrarArea('emp-1', 'area-ti', nombre: 'Tecnología');

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'PATCH');
    expect(enviado.cuerpo, {'nombre': 'Tecnología'});
  });

  test('inactivarArea lo pide a la ruta de su id, sin cuerpo', () async {
    // Arrange
    const ruta = '$_empresa/areas/area-ti/inactivar';
    final cliente = ClienteHttpFalso({ruta: null});

    // Act
    await CentrosApi(cliente).inactivarArea('emp-1', 'area-ti');

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'POST');
    expect(enviado.ruta, ruta);
    expect(enviado.cuerpo, isNull);
  });
}
