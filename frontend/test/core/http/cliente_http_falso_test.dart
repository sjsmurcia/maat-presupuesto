import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';

void main() {
  test('obtener con una ruta conocida devuelve su ejemplo', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/empresas': [
        {'id': 'e1', 'nombre': 'Universidad Ejemplo'},
      ],
    });

    // Act
    final respuesta = await cliente.obtener('/empresas');

    // Assert
    expect(respuesta, [
      {'id': 'e1', 'nombre': 'Universidad Ejemplo'},
    ]);
  });

  test('obtener con una ruta sin ejemplo falla como la API, con 404', () {
    final cliente = ClienteHttpFalso(const {});

    expect(
      () => cliente.obtener('/tablero'),
      throwsA(
        isA<ErrorDeApi>()
            .having((e) => e.codigo, 'codigo', 404)
            .having((e) => e.mensaje, 'mensaje', contains('/tablero')),
      ),
    );
  });

  test('enviar guarda lo enviado para que el test lo revise', () async {
    final cliente = ClienteHttpFalso({'/presupuesto/aprobar': null});

    await cliente.enviar('/presupuesto/aprobar', cuerpo: {'anio': 2027});

    expect(cliente.enviados.single.cuerpo, {'anio': 2027});
    expect(cliente.enviados.single.metodo, 'POST');
  });

  test('actualizar guarda el método PATCH, la ruta y el cuerpo', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'/empresas/e1/cuentas/5204': null});

    // Act
    await cliente.actualizar(
      '/empresas/e1/cuentas/5204',
      cuerpo: {'activa': false},
    );

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'PATCH');
    expect(enviado.ruta, '/empresas/e1/cuentas/5204');
    expect(enviado.cuerpo, {'activa': false});
  });

  test('reemplazar guarda el método PUT, la ruta y el cuerpo', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'/empresas/e1/centros/CC-1920': null});

    // Act
    await cliente.reemplazar(
      '/empresas/e1/centros/CC-1920',
      cuerpo: {'tipo': 'ESPECIFICO'},
    );

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'PUT');
    expect(enviado.ruta, '/empresas/e1/centros/CC-1920');
    expect(enviado.cuerpo, {'tipo': 'ESPECIFICO'});
  });

  test('borrar guarda el método DELETE y la ruta', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'/empresas/e1/lineas/l1': null});

    // Act
    await cliente.borrar('/empresas/e1/lineas/l1');

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'DELETE');
    expect(enviado.ruta, '/empresas/e1/lineas/l1');
  });

  test('subirArchivo guarda el nombre del archivo y los campos', () async {
    // Arrange
    final cliente = ClienteHttpFalso({'/empresas/e1/real': null});

    // Act
    await cliente.subirArchivo(
      '/empresas/e1/real',
      nombre: 'octubre.csv',
      bytes: [1, 2, 3],
      campos: {'mes_desde': '10'},
    );

    // Assert
    final enviado = cliente.enviados.single;
    expect(enviado.metodo, 'POST');
    expect(enviado.cuerpo, {'mes_desde': '10', 'archivo': 'octubre.csv'});
  });

  test('descargar devuelve los bytes de su ejemplo y anota la ruta', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/empresas/e1/cuentas/plantilla': [1, 2, 3],
    });

    // Act
    final bytes = await cliente.descargar('/empresas/e1/cuentas/plantilla');

    // Assert
    expect(bytes, [1, 2, 3]);
    expect(cliente.leidas, ['/empresas/e1/cuentas/plantilla']);
  });

  test('una respuesta ErrorDeApi 401 se lanza con su código y mensaje', () {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/auth/sesion': const ErrorDeApi(
        401,
        'El correo o la contraseña no coinciden. '
        'Revisa los dos y vuelve a intentarlo.',
      ),
    });

    // Act y Assert
    expect(
      () => cliente.enviar(
        '/auth/sesion',
        cuerpo: {'correo': 'analista@ejemplo.edu', 'contrasena': 'x'},
      ),
      throwsA(
        isA<ErrorDeApi>()
            .having((e) => e.codigo, 'codigo', 401)
            .having(
              (e) => e.mensaje,
              'mensaje',
              'El correo o la contraseña no coinciden. '
                  'Revisa los dos y vuelve a intentarlo.',
            ),
      ),
    );
  });

  test('una respuesta que es función recibe el cuerpo enviado', () async {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/eco': (Object? cuerpo) => {'recibido': cuerpo},
    });

    // Act
    final respuesta = await cliente.enviar('/eco', cuerpo: {'anio': 2027});

    // Assert
    expect(respuesta, {
      'recibido': {'anio': 2027},
    });
  });

  test('una respuesta que es función y devuelve ErrorDeApi lo lanza', () {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/eco': (Object? cuerpo) => const ErrorDeApi(401, 'No entra.'),
    });

    // Act y Assert
    expect(
      () => cliente.enviar('/eco', cuerpo: const {}),
      throwsA(
        isA<ErrorDeApi>()
            .having((e) => e.codigo, 'codigo', 401)
            .having((e) => e.mensaje, 'mensaje', 'No entra.'),
      ),
    );
  });

  test('una respuesta ErrorDeApi 422 llega con el campo que falló', () {
    // Arrange
    final cliente = ClienteHttpFalso({
      '/empresas/e1/centros/CC-1920': const ErrorDeApi(
        422,
        'CC-1920 tiene la regla RD-02. Un CeCo específico no puede tener '
        'regla: quita la regla antes de cambiar el tipo, o déjalo genérico. '
        'No se guardó ningún cambio.',
        campo: 'tipo',
      ),
    });

    // Act y Assert
    expect(
      () => cliente.reemplazar(
        '/empresas/e1/centros/CC-1920',
        cuerpo: {'tipo': 'ESPECIFICO'},
      ),
      throwsA(
        isA<ErrorDeApi>()
            .having((e) => e.codigo, 'codigo', 422)
            .having((e) => e.campo, 'campo', 'tipo')
            .having((e) => e.mensaje, 'mensaje', contains('RD-02')),
      ),
    );
  });

  test(
    'renovarSesion con el refresco de ejemplo devuelve su token y su correo',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso(const {
        '/auth/refresh': {
          'access_token': 'tk-demo',
          'correo': 'analista@ejemplo.edu',
        },
      });

      // Act
      final renovada = await cliente.renovarSesion();

      // Assert
      expect(renovada, (token: 'tk-demo', correo: 'analista@ejemplo.edu'));
    },
  );

  test('renovarSesion sin el refresco de ejemplo no hay sesión', () async {
    // Arrange
    final cliente = ClienteHttpFalso(const {});

    // Act
    final renovada = await cliente.renovarSesion();

    // Assert
    expect(renovada, isNull);
  });
}
