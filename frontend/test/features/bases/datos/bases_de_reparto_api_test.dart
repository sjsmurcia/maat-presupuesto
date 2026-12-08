import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/cliente_http_falso.dart';
import 'package:maat_presupuesto/features/bases/datos/bases_de_reparto_api.dart';

import '../ejemplos_de_prueba.dart';

void main() {
  test(
    'listarBases lee cada versión con sus valores y si es vigente',
    () async {
      // Arrange
      final api = BasesDeRepartoApi(ClienteHttpFalso(respuestasDePrueba));

      // Act
      final bases = await api.listarBases('emp-demo', 2026);

      // Assert
      final [vigente, reemplazada] = bases.single.versiones;
      expect(bases.single.nombre, 'Metros cuadrados');
      expect((vigente.mesDesde, vigente.esVigente), (1, true));
      expect(vigente.valores.first.destino, 'CC-1000');
      expect(vigente.valores.first.valor, Decimal.parse('120.5'));
      expect((reemplazada.esVigente, reemplazada.creadaPor), (false, analista));
    },
  );
}
