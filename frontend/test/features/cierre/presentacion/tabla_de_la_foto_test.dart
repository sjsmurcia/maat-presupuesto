import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/cierre/datos/cierre_api.dart';
import 'package:maat_presupuesto/features/cierre/datos/ejemplos_cierre.dart';
import 'package:maat_presupuesto/features/cierre/datos/foto_del_cierre.dart';
import 'package:maat_presupuesto/features/cierre/presentacion/tabla_de_la_foto.dart';

import '../../../core/widgets/montar.dart';

const _contabilidad = 'a0000000-0000-0000-0000-000000000004';
const Map<String, String> _areas = {
  'a0000000-0000-0000-0000-000000000001': 'Administración',
  'a0000000-0000-0000-0000-000000000003': 'Tecnología',
  _contabilidad: 'Contabilidad',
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
    expect(find.text('Tecnología'), findsOneWidget);
    expect(find.text('Administración'), findsNWidgets(2));
    expect(find.text('Contabilidad'), findsOneWidget);
    expect(find.text('DISTRIBUIDO'), findsOneWidget);
    expect(find.text('CENTRALIZADO'), findsNWidgets(2));
    expect(find.text('9,000.00'), findsOneWidget);
    expect(find.text('1,250.50'), findsOneWidget);
    expect(find.text('10,400.00'), findsOneWidget);
    expect(find.text('3,750.50'), findsOneWidget);
  });

  testWidgets('la tabla nombra sus columnas como la API y el lienzo', (
    tester,
  ) async {
    // Act
    await montar(tester, TablaDeLaFoto(foto: _octubre, areas: _areas));

    // Assert
    final titulos = [
      'CUENTA',
      'DÓNDE CAYÓ',
      'CENTRO',
      'ÁREA',
      'PRESUPUESTO',
      'REAL DEL MES',
      'DESTINO',
    ];
    final izquierdas = [
      for (final titulo in titulos) tester.getTopLeft(find.text(titulo)).dx,
    ];
    expect(izquierdas, [...izquierdas]..sort());
    expect(find.text('VIENE DE'), findsNothing);
  });

  testWidgets('cada fila pone su origen bajo DÓNDE CAYÓ y su centro bajo '
      'CENTRO', (tester) async {
    // Act
    await montar(tester, TablaDeLaFoto(foto: _octubre, areas: _areas));

    // Assert: el monto cayó en CC-1920 y CC-1920 lo repartió a CC-1100.
    double izquierda(String texto) => tester.getTopLeft(find.text(texto)).dx;
    expect(izquierda('CC-1920'), izquierda('DÓNDE CAYÓ'));
    expect(izquierda('CC-1100'), izquierda('CENTRO'));
    expect(izquierda('Contabilidad'), izquierda('ÁREA'));
  });

  testWidgets('un área sin nombre se muestra con su id', (tester) async {
    // Act
    await montar(tester, TablaDeLaFoto(foto: _octubre, areas: const {}));

    // Assert
    expect(find.text(_contabilidad), findsOneWidget);
  });
}
