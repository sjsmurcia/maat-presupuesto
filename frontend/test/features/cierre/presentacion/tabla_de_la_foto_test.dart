import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';
import 'package:maat_presupuesto/features/cierre/datos/foto_del_cierre.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/tabla_de_la_foto.dart';

import '../../../core/widgets/montar.dart';

const _ventas = 'a0000000-0000-0000-0000-000000000005';
const _areas = {
  'a0000000-0000-0000-0000-000000000003': 'Tecnología',
  _ventas: 'Ventas',
};

/// La vista previa de octubre de los ejemplos, leída como la lee la API.
final FotoDelCierre _octubre = FotoDelCierre.desdeJson(
  ejemplosCierre[rutaDelCierre(idEmpresaDemo, anioDemo, mesAbiertoDemo)]!
      as Map<String, Object?>,
);

void main() {
  testWidgets('la tabla muestra cada fila con su área, su destino, sus montos '
      'y el total de la API', (tester) async {
    // Act
    await montar(tester, TablaDeLaFoto(foto: _octubre, areas: _areas));

    // Assert
    expect(find.text('Tecnología'), findsNWidgets(3));
    expect(find.text('Ventas'), findsOneWidget);
    expect(find.text('DISTRIBUIDO'), findsOneWidget);
    expect(find.text('CENTRALIZADO'), findsNWidgets(2));
    expect(find.text('9,000.00'), findsOneWidget);
    expect(find.text('1,250.50'), findsOneWidget);
    expect(find.text('10,400.00'), findsOneWidget);
    expect(find.text('3,750.50'), findsOneWidget);
  });

  testWidgets('el origen se nombra solo si el monto llegó de otro centro', (
    tester,
  ) async {
    // Act
    await montar(tester, TablaDeLaFoto(foto: _octubre, areas: _areas));

    // Assert: CC-2100 recibió de CC-1900; CC-1920 se quedó en sí mismo.
    expect(find.text('CC-1900'), findsOneWidget);
    expect(find.text('CC-1920'), findsOneWidget);
  });

  testWidgets('un área sin nombre se muestra con su id', (tester) async {
    // Act
    await montar(tester, TablaDeLaFoto(foto: _octubre, areas: const {}));

    // Assert
    expect(find.text(_ventas), findsOneWidget);
  });
}
