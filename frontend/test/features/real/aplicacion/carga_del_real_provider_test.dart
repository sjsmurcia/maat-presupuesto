import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/app/proveedores.dart';
import 'package:maat_presupuesto/core/archivos/elegir_archivo.dart';
import 'package:maat_presupuesto/core/http/cliente_http.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/sesion/sesion_provider.dart';
import 'package:maat_presupuesto/features/real/aplicacion/carga_del_real_provider.dart';
import 'package:maat_presupuesto/features/real/aplicacion/historial_del_real_provider.dart';
import 'package:maat_presupuesto/features/real/datos/ejemplos_real.dart';

import '../../../core/montar_pantalla.dart';

const _ruta = '/empresas/emp-demo/ejercicios/2026/real';
final ArchivoElegido _archivo = (
  nombre: 'real-2026-10.csv',
  bytes: Uint8List(0),
);

const _rechazoDelCierre = ErrorDeApi(
  409,
  'El ejercicio 2026 tiene los 12 meses cerrados: ya no recibe archivos del '
  'real',
);

final _sinConexion = Exception('sin conexión');

/// El falso que, al subir a …/real, falla sin mensaje de la API, como dio
/// cuando no hay red.
class _SinConexion extends ClienteHttpFalso {
  _SinConexion(super._respuestas);

  @override
  Future<Object?> subirArchivo(
    String ruta, {
    required String nombre,
    required List<int> bytes,
    Map<String, String> campos = const {},
  }) async {
    if (ruta == _ruta) throw _sinConexion;
    return super.subirArchivo(
      ruta,
      nombre: nombre,
      bytes: bytes,
      campos: campos,
    );
  }
}

/// El estado con la empresa demo y el falso con [respuestas]. Se escucha
/// para que el autoDispose no lo descarte entre una llamada y otra.
(ProviderContainer, ClienteHttpFalso) _contenedor(
  Map<String, Object?> respuestas, {
  ClienteHttpFalso Function(Map<String, Object?>) crearCliente =
      ClienteHttpFalso.new,
}) {
  final cliente = crearCliente(respuestas);
  final contenedor = ProviderContainer.test(
    overrides: [
      clienteHttpProvider.overrideWithValue(cliente),
      empresaElegidaProvider.overrideWithValue(empresaDePrueba),
    ],
  )..listen(cargaDelRealProvider, (_, _) {});
  return (contenedor, cliente);
}

CargaDelRealNotifier _carga(ProviderContainer contenedor) =>
    contenedor.read(cargaDelRealProvider.notifier);

void main() {
  test('elegir un archivo pide un CSV o un XLSX y queda en su vista '
      'previa', () async {
    // Arrange
    final (contenedor, cliente) = _contenedor({
      '$_ruta/vista-previa': vistaPreviaSinErrores,
    });
    final pedidas = <List<String>>[];

    // Act
    await _carga(contenedor).elegirArchivo((extensiones) async {
      pedidas.add(extensiones);
      return _archivo;
    });

    // Assert
    expect(pedidas, [
      ['csv', 'xlsx'],
    ]);
    final enviado = cliente.enviados.single;
    expect((enviado.metodo, enviado.ruta), ('POST', '$_ruta/vista-previa'));
    expect(enviado.cuerpo, {'archivo': 'real-2026-10.csv'});
    final paso = contenedor.read(cargaDelRealProvider) as EnVistaPrevia;
    expect(paso.vista.movimientos, 1312);
  });

  test('cerrar el diálogo sin elegir no envía nada', () async {
    // Arrange
    final (contenedor, cliente) = _contenedor({});

    // Act
    await _carga(contenedor).elegirArchivo((_) async => null);

    // Assert
    expect(cliente.enviados, isEmpty);
    expect(contenedor.read(cargaDelRealProvider), isA<SinArchivo>());
  });

  test('un rechazo de la vista previa queda con su mensaje', () async {
    // Arrange
    final (contenedor, _) = _contenedor({
      '$_ruta/vista-previa': _rechazoDelCierre,
    });

    // Act
    await _carga(contenedor).elegirArchivo((_) async => _archivo);

    // Assert
    final paso = contenedor.read(cargaDelRealProvider) as SinArchivo;
    expect(paso.rechazo, _rechazoDelCierre.mensaje);
  });

  test('confirmar envía el mismo archivo a …/real y queda cargado', () async {
    // Arrange
    final (contenedor, cliente) = _contenedor({
      '$_ruta/vista-previa': vistaPreviaSinErrores,
      _ruta: null,
    });
    await _carga(contenedor).elegirArchivo((_) async => _archivo);

    // Act
    await _carga(contenedor).confirmar();

    // Assert
    final enviado = cliente.enviados.last;
    expect((enviado.metodo, enviado.ruta), ('POST', _ruta));
    expect(enviado.cuerpo, {'archivo': 'real-2026-10.csv'});
    expect(contenedor.read(cargaDelRealProvider), isA<Cargado>());
  });

  test('un rechazo al confirmar queda con su mensaje', () async {
    // Arrange
    final (contenedor, _) = _contenedor({
      '$_ruta/vista-previa': vistaPreviaSinErrores,
      _ruta: _rechazoDelCierre,
    });
    await _carga(contenedor).elegirArchivo((_) async => _archivo);

    // Act
    await _carga(contenedor).confirmar();

    // Assert
    final paso = contenedor.read(cargaDelRealProvider) as SinArchivo;
    expect(paso.rechazo, _rechazoDelCierre.mensaje);
  });

  test('un fallo sin mensaje de la API al confirmar deja confirmar de '
      'nuevo', () async {
    // Arrange
    final (contenedor, _) = _contenedor({
      '$_ruta/vista-previa': vistaPreviaSinErrores,
    }, crearCliente: _SinConexion.new);
    await _carga(contenedor).elegirArchivo((_) async => _archivo);

    // Act
    final confirmacion = _carga(contenedor).confirmar();

    // Assert
    await expectLater(confirmacion, throwsA(same(_sinConexion)));
    final paso = contenedor.read(cargaDelRealProvider) as EnVistaPrevia;
    expect(paso.estaConfirmando, isFalse);
  });

  test('confirmar sin vista previa no envía nada', () async {
    // Arrange
    final (contenedor, cliente) = _contenedor({_ruta: null});

    // Act
    await _carga(contenedor).confirmar();

    // Assert
    expect(cliente.enviados, isEmpty);
  });

  test('confirmar vuelve a pedir el historial, que trae de la API la carga '
      'nueva (D41)', () async {
    // Arrange
    final (contenedor, _) = _contenedor({
      '$_ruta/vista-previa': vistaPreviaSinErrores,
      _ruta: historialDeEjemplo,
    });
    final cargando = <bool>[];
    contenedor.listen(
      historialDelRealProvider,
      (_, historial) => cargando.add(historial.isLoading),
      fireImmediately: true,
    );
    await contenedor.read(historialDelRealProvider.future);
    await _carga(contenedor).elegirArchivo((_) async => _archivo);

    // Act
    await _carga(contenedor).confirmar();
    await contenedor.read(historialDelRealProvider.future);

    // Assert: se leyó dos veces, una al abrir y otra al confirmar
    expect(cargando, [true, false, true, false]);
  });
}
