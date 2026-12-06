import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';

final _api = CierreApi(ClienteHttpFalso(ejemplosCierre));
const _tecnologia = 'a0000000-0000-0000-0000-000000000003';

void main() {
  test(
    'verFoto del mes abierto lee cada fila con su dinero en Decimal',
    () async {
      // Act
      final foto = await _api.verFoto(idEmpresaDemo, anioDemo, mesAbiertoDemo);

      // Assert: el presupuesto directo de un área no lleva centro (D97).
      final directo = foto.filas.first;
      expect((foto.mes, foto.estaCerrado, foto.filas.length), (10, false, 4));
      expect(
        (directo.areaId, directo.centro, directo.origen),
        (_tecnologia, null, null),
      );
      expect((directo.destino, directo.motivo), ('DIRECTO', null));
      expect(directo.presupuesto, Decimal.parse('9000.00'));
      expect(foto.filas.last.real, Decimal.parse('1250.50'));
    },
  );

  test(
    'verFoto lee los avisos con su motivo y los totales de la API',
    () async {
      // Act
      final foto = await _api.verFoto(idEmpresaDemo, anioDemo, mesAbiertoDemo);

      // Assert
      final avisos = [for (final a in foto.avisos) (a.generico, a.motivo)];
      expect(avisos, [
        ('CC-1920', 'SIN_REGLA'),
        ('CC-1930', 'NO_ALCANZA_PARA_LOS_FIJOS'),
      ]);
      expect(foto.avisos.last.real, Decimal.parse('2000.00'));
      expect(foto.totalPresupuesto, Decimal.parse('10400.00'));
      expect(foto.totalReal, Decimal.parse('3750.50'));
    },
  );

  test('verFoto de un mes cerrado dice que está cerrado', () async {
    // Act
    final foto = await _api.verFoto(idEmpresaDemo, anioDemo, 9);

    // Assert
    expect((foto.mes, foto.estaCerrado), (9, true));
  });

  test('verNombresDeAreas devuelve el nombre de cada área por su id', () async {
    // Act
    final nombres = await _api.verNombresDeAreas(idEmpresaDemo);

    // Assert: son las áreas de la semilla de la demo, con sus mismos ids.
    expect(nombres, {
      'a0000000-0000-0000-0000-000000000001': 'Administración',
      'a0000000-0000-0000-0000-000000000002': 'Comercial',
      'a0000000-0000-0000-0000-000000000004': 'Contabilidad',
      _tecnologia: 'Tecnología',
      'a0000000-0000-0000-0000-000000000005': 'Ventas',
    });
  });

  test('los ejemplos de las áreas traen los campos que manda la API', () {
    // Arrange: otras pantallas leen la misma ruta con todos sus campos.
    final areas = ejemplosCierre['/empresas/emp-demo/areas']! as List<Object?>;

    // Assert
    for (final area in areas.cast<Map<String, Object?>>()) {
      expect(
        area.keys,
        unorderedEquals([
          'id',
          'codigo',
          'nombre',
          'area_superior_id',
          'activa',
        ]),
      );
    }
  });

  test(
    'cerrar envía un POST sin cuerpo a la ruta del cierre del mes',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso(ejemplosCierre);

      // Act
      await CierreApi(cliente).cerrar(idEmpresaDemo, anioDemo, mesAbiertoDemo);

      // Assert
      const ruta = '/empresas/emp-demo/ejercicios/2026/meses/10/cierre';
      expect(cliente.enviados, [(metodo: 'POST', ruta: ruta, cuerpo: null)]);
    },
  );
}
