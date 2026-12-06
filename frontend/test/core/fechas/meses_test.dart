import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/fechas/meses.dart';

void main() {
  test('nombreDelMes da el mes de 1 a 12 en minúscula, como va en una '
      'frase', () {
    // Arrange, Act y Assert
    expect(
      [nombreDelMes(1), nombreDelMes(10), nombreDelMes(12)],
      [
        'enero',
        'octubre',
        'diciembre',
      ],
    );
  });

  test('nombreConMayuscula da el mes al inicio de una frase', () {
    // Arrange, Act y Assert
    expect(nombreConMayuscula(10), 'Octubre');
  });

  test('mesYAnio escribe el mes como el lienzo', () {
    // Arrange, Act y Assert
    expect(mesYAnio(10, 2026), 'octubre 2026');
  });

  test('mesCorto da las tres primeras letras del mes', () {
    // Arrange, Act y Assert
    expect([mesCorto(1), mesCorto(9)], ['ene', 'sep']);
  });
}
