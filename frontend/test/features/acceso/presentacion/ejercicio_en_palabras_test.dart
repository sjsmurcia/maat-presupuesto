import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/sesion/sesion.dart';
import 'package:maat_presupuesto/features/acceso/presentacion/ejercicio_en_palabras.dart';

import '../../../core/montar_pantalla.dart';

void main() {
  for (final (estado, mes, esperado) in [
    ('BORRADOR', 10, 'presupuesto 2026 en BORRADOR'),
    ('APROBADO', 10, 'octubre 2026 ABIERTO'),
    ('APROBADO', 1, 'enero 2026 ABIERTO'),
    ('APROBADO', null, '2026 con los 12 meses cerrados'),
  ]) {
    test('describirEjercicio con $estado y el mes $mes dice "$esperado"', () {
      // Arrange
      final empresa = empresaCon(estadoPresupuesto: estado, mesAbierto: mes);

      // Act
      final texto = describirEjercicio(empresa);

      // Assert
      expect(texto, esperado);
    });
  }

  test('describirEjercicio sin ejercicio actual dice que no hay presupuesto '
      'todavía', () {
    // Arrange
    const empresa = EmpresaElegida(
      id: 'emp-nueva',
      nombre: 'Empresa Nueva',
      rol: 'Analista de presupuesto',
      permisos: permisosDelAnalista,
      areas: null,
      ejercicioActual: null,
      mesAbierto: null,
      estadoPresupuesto: null,
    );

    // Act
    final texto = describirEjercicio(empresa);

    // Assert
    expect(texto, 'sin presupuesto todavía');
  });
}
