import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/reglas/datos/bases_api.dart';
import 'package:maat_presupuesto/features/reglas/datos/reglas_api.dart';

/// Anota los parámetros de cada GET: el falso responde por ruta y no los
/// mira, y sin `anio` la API de las bases responde 422.
class _ClienteQueAnotaParametros extends ClienteHttpFalso {
  _ClienteQueAnotaParametros(super._respuestas);

  final List<Map<String, String>> parametrosPedidos = [];

  @override
  Future<Object?> obtener(
    String ruta, {
    Map<String, String> parametros = const {},
  }) {
    parametrosPedidos.add(parametros);
    return super.obtener(ruta, parametros: parametros);
  }
}

Map<String, Object?> _centro(
  String codigo, {
  required bool recibe,
  String? tipo,
  bool activo = true,
}) => {
  'codigo': codigo,
  'nombre': 'Centro $codigo',
  'codigo_superior': null,
  'tipo': tipo ?? (recibe ? 'ESPECIFICO' : 'GENERICO'),
  'area_id': 'a-1',
  'activo': activo,
  'recibe_de_reglas': recibe,
};

Map<String, Object?> _cuenta(String codigo, {required bool seReparte}) => {
  'codigo': codigo,
  'nombre': 'Cuenta $codigo',
  'codigo_superior': '5',
  'naturaleza': 'GASTO',
  'es_detalle': true,
  'activa': true,
  'recibe_presupuesto': true,
  'se_reparte': seReparte,
};

void main() {
  test('listarVersiones pide las reglas del ejercicio en su ruta', () async {
    // Arrange: el falso responde solo en la ruta exacta.
    final cliente = ClienteHttpFalso({
      '/empresas/emp-1/ejercicios/2026/reglas': [
        {
          'id': 'rg-1',
          'generico': 'CC-1910',
          'cuenta': '5201',
          'mes_desde': 1,
          'creada_por': null,
          'creada_en': '2026-01-05T15:00:00+00:00',
          'reemplazada_en': null,
          'fijos': <Object?>[],
          'pedazos': [
            {'porcentaje': '100', 'centro': 'CC-1000'},
          ],
        },
      ],
    });

    // Act
    final versiones = await ReglasApi(cliente).listarVersiones('emp-1', 2026);

    // Assert
    expect([for (final v in versiones) v.id], ['rg-1']);
  });

  test(
    'listarBases pide las bases de la empresa con el año del ejercicio',
    () async {
      // Arrange
      final cliente = _ClienteQueAnotaParametros({
        '/empresas/emp-1/bases': [
          {'id': 'base-1', 'nombre': 'Empleados', 'versiones': <Object?>[]},
        ],
      });

      // Act
      final bases = await BasesApi(cliente).listarBases('emp-1', 2026);

      // Assert
      expect([for (final base in bases) base.nombre], ['Empleados']);
      expect(cliente.parametrosPedidos, [
        {'anio': '2026'},
      ]);
    },
  );

  test(
    'listarReceptores da los centros que la API marca que reciben de una '
    'regla, en su orden',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '/empresas/emp-1/centros': [
          _centro('CC-1000', recibe: true),
          _centro('CC-1910', recibe: false),
          _centro('CC-1990', recibe: true),
        ],
      });

      // Act
      final receptores = await ReglasApi(cliente).listarReceptores('emp-1');

      // Assert
      expect(
        [for (final receptor in receptores) (receptor.codigo, receptor.nombre)],
        [('CC-1000', 'Centro CC-1000'), ('CC-1990', 'Centro CC-1990')],
      );
    },
  );
  test(
    'listarGenericos da los genéricos activos con su nombre, en su orden',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '/empresas/emp-1/centros': [
          _centro('CB-0100', recibe: false, tipo: 'CEBE'),
          _centro('CC-1000', recibe: true),
          _centro('CC-1910', recibe: false),
          _centro('CC-1920', recibe: false),
          _centro('CC-1930', recibe: false, activo: false),
        ],
      });

      // Act
      final genericos = await ReglasApi(cliente).listarGenericos('emp-1');

      // Assert: un genérico inactivo ya no recibe una regla nueva (D86).
      expect(genericos, {
        'CC-1910': 'Centro CC-1910',
        'CC-1920': 'Centro CC-1920',
      });
    },
  );

  test(
    'listarCuentasQueSeReparten da las que la API marca con se_reparte, en '
    'su orden',
    () async {
      // Arrange
      final cliente = ClienteHttpFalso({
        '/empresas/emp-1/cuentas': [
          _cuenta('4101', seReparte: false),
          _cuenta('5201', seReparte: true),
          _cuenta('5299', seReparte: false),
          _cuenta('6101', seReparte: true),
        ],
      });

      // Act
      final cuentas = await ReglasApi(
        cliente,
      ).listarCuentasQueSeReparten('emp-1');

      // Assert: la pantalla no decide qué cuentas se reparten (D85 y D91).
      expect(cuentas, {'5201': 'Cuenta 5201', '6101': 'Cuenta 6101'});
    },
  );
}
