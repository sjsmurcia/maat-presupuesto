import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/features/cuentas/datos/cuenta.dart';

void main() {
  test('Cuenta.desdeJson lee los campos de GET /cuentas tal cual', () {
    // Arrange
    const json = <String, Object?>{
      'codigo': '5299',
      'nombre': 'Papelería (en desuso)',
      'codigo_superior': '5',
      'naturaleza': 'GASTO',
      'es_detalle': true,
      'activa': false,
      'recibe_presupuesto': false,
    };

    // Act
    final cuenta = Cuenta.desdeJson(json);

    // Assert
    expect(
      (
        cuenta.codigo,
        cuenta.nombre,
        cuenta.codigoSuperior,
        cuenta.naturaleza,
        cuenta.esDetalle,
        cuenta.activa,
        cuenta.recibePresupuesto,
      ),
      ('5299', 'Papelería (en desuso)', '5', 'GASTO', true, false, false),
    );
  });

  test('Cuenta.desdeJson de una cuenta raíz deja el superior en null', () {
    // Arrange
    const json = <String, Object?>{
      'codigo': '4',
      'nombre': 'Ingresos',
      'codigo_superior': null,
      'naturaleza': 'INGRESO',
      'es_detalle': false,
      'activa': true,
      'recibe_presupuesto': false,
    };

    // Act
    final cuenta = Cuenta.desdeJson(json);

    // Assert
    expect(cuenta.codigoSuperior, isNull);
  });
}
