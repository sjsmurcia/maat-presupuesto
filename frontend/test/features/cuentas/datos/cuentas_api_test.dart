import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta_nueva.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuentas_api.dart';

const _ruta = '/empresas/emp-1/cuentas';

void main() {
  final archivo = (nombre: 'cuentas.xlsx', bytes: Uint8List(0));

  test('listar pide el catálogo de la empresa', () async {
    // Arrange
    final cliente = ClienteHttpFalso({_ruta: <Object?>[]});

    // Act
    final cuentas = await CuentasApi(cliente).listar('emp-1');

    // Assert
    expect(cliente.leidas, [_ruta]);
    expect(cuentas, isEmpty);
  });

  test('descargarPlantilla pide la plantilla del catálogo y da sus '
      'bytes', () async {
    // Arrange
    final api = CuentasApi(
      ClienteHttpFalso({
        '$_ruta/plantilla': [0x50, 0x4B],
      }),
    );

    // Act
    final bytes = await api.descargarPlantilla('emp-1');

    // Assert
    expect(bytes, [0x50, 0x4B]);
  });

  test('verVistaPrevia sube el archivo y cuenta las cuentas, las de '
      'detalle y los errores', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '$_ruta/vista-previa': {
        'cuentas': [
          {'codigo': '5', 'es_detalle': false},
          {'codigo': '5101', 'es_detalle': true},
          {'codigo': '5102', 'es_detalle': true},
        ],
        'errores': [
          {'fila': 4, 'mensaje': 'La cuenta superior 9 no existe'},
        ],
      },
    });

    // Act
    final vista = await CuentasApi(cliente).verVistaPrevia('emp-1', archivo);

    // Assert
    expect(cliente.enviados.single.cuerpo, {'archivo': 'cuentas.xlsx'});
    expect(vista.cuentas, 3);
    expect(vista.deDetalle, 2);
    expect(vista.errores.single.fila, 4);
    expect(vista.errores.single.mensaje, 'La cuenta superior 9 no existe');
  });

  test('importar sube el archivo a la ruta que lo agrega', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_ruta/archivo': <Object?>[]});

    // Act
    await CuentasApi(cliente).importar('emp-1', archivo);

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.ruta, '$_ruta/archivo');
    expect(enviado.cuerpo, {'archivo': 'cuentas.xlsx'});
  });

  for (final (caso, superior, esDetalle) in [
    ('de detalle, debajo de otra', '52', true),
    ('de grupo, de primer nivel', null, false),
  ]) {
    test(
      'agregar manda la cuenta nueva $caso con los nombres de la API',
      () async {
        // Arrange
        final cliente = ClienteHttpFalso({_ruta: null});
        final cuenta = CuentaNueva(
          codigo: '5210',
          nombre: 'Licencias de software',
          codigoSuperior: superior,
          naturaleza: 'GASTO',
          esDetalle: esDetalle,
        );

        // Act
        await CuentasApi(cliente).agregar('emp-1', cuenta);

        // Assert
        final enviado = cliente.enviados.single;
        expect(enviado.metodo, 'POST');
        expect(enviado.ruta, _ruta);
        expect(enviado.cuerpo, {
          'codigo': '5210',
          'nombre': 'Licencias de software',
          'codigo_superior': superior,
          'naturaleza': 'GASTO',
          'es_detalle': esDetalle,
        });
      },
    );
  }

  test('renombrar manda solo el nombre nuevo a la ruta de la cuenta', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_ruta/5208': null});

    // Act
    await CuentasApi(
      cliente,
    ).renombrar('emp-1', '5208', nombre: 'Licencias de software');

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'PATCH');
    expect(enviado.ruta, '$_ruta/5208');
    expect(enviado.cuerpo, {'nombre': 'Licencias de software'});
  });

  test('inactivar lo pide a la ruta de la cuenta, sin cuerpo', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_ruta/5208/inactivar': null});

    // Act
    await CuentasApi(cliente).inactivar('emp-1', '5208');

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'POST');
    expect(enviado.ruta, '$_ruta/5208/inactivar');
    expect(enviado.cuerpo, isNull);
  });

  test('un código con un carácter de URL va codificado en la ruta', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'$_ruta/52%3F01/inactivar': null});

    // Act
    await CuentasApi(cliente).inactivar('emp-1', '52?01');

    // Assert
    expect(cliente.enviados.single.ruta, '$_ruta/52%3F01/inactivar');
  });
}
