import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/avisos/motivos.dart';

void main() {
  test('motivoEnPalabras dice por qué un monto se quedó en su genérico', () {
    // Act
    final motivos = [
      for (final motivo in [
        'SIN_REGLA',
        'NO_ALCANZA_PARA_LOS_FIJOS',
        'BASE_SIN_VALORES',
      ])
        motivoEnPalabras(motivo),
    ];

    // Assert
    expect(motivos, [
      'No tiene regla.',
      'El monto del mes no alcanza para los fijos de su regla.',
      'La base de su regla no tiene valores este mes.',
    ]);
  });

  test('motivoEnPalabras con un motivo que no conoce lo deja como llega', () {
    // Act
    final motivo = motivoEnPalabras('OTRO_MOTIVO');

    // Assert
    expect(motivo, 'OTRO_MOTIVO');
  });
}
