import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/navegador/navegador.dart';

void main() {
  test('enTurnoEntrePestanas devuelve lo que devuelve la tarea', () async {
    // Act
    final resultado = await enTurnoEntrePestanas(() async => 'tk-nuevo');

    // Assert
    expect(resultado, 'tk-nuevo');
  });

  test(
    'en el navegador, dos tareas en turno no se cruzan: la segunda espera a '
    'la primera',
    () async {
      // Arrange
      final orden = <String>[];
      final sigueLaPrimera = Completer<void>();

      // Act
      final primera = enTurnoEntrePestanas(() async {
        orden.add('empieza la primera');
        await sigueLaPrimera.future;
        orden.add('termina la primera');
      });
      final segunda = enTurnoEntrePestanas(() async {
        orden.add('empieza la segunda');
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));
      sigueLaPrimera.complete();
      await Future.wait([primera, segunda]);

      // Assert
      expect(orden, [
        'empieza la primera',
        'termina la primera',
        'empieza la segunda',
      ]);
    },
    testOn: 'browser',
  );
}
