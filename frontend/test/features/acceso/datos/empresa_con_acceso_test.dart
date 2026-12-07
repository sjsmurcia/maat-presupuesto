import 'package:flutter_test/flutter_test.dart';
import 'package:maat_presupuesto/core/http/empresa_demo.dart';
import 'package:maat_presupuesto/features/acceso/datos/ejemplos_acceso.dart';
import 'package:maat_presupuesto/features/acceso/datos/empresa_con_acceso.dart';

import '../../../core/montar_pantalla.dart';

/// Un responsable de área en una empresa sin ejercicio del año de hoy.
const _delResponsable = <String, Object?>{
  'id': 'emp-otra',
  'nombre': 'Instituto Ejemplo',
  'rol': {'codigo': 'responsable', 'nombre': 'Responsable de área'},
  'permisos': ['presupuesto.ver', 'tablero.ver'],
  'areas': ['area-ti'],
  'ejercicio_actual': null,
  'mes_abierto': null,
  'estado_presupuesto': null,
};

void main() {
  test('desdeJson con el ejemplo del falso arma la empresa demo del '
      'analista', () {
    // Arrange
    final json = (ejemplosAcceso['/empresas']! as List<Object?>).single;

    // Act
    final fila = EmpresaConAcceso.desdeJson(json! as Map<String, Object?>);

    // Assert
    expect(fila.empresa.rol, 'Analista de presupuesto');
    expect(fila.empresa.id, idEmpresaDemo);
    expect(fila.empresa.nombre, 'Empresa Demo');
    expect(fila.empresa.permisos, permisosDelAnalista);
    expect(fila.empresa.areas, isNull);
    expect(fila.empresa.ejercicioActual, anioDemo);
    expect(fila.empresa.mesAbierto, mesAbiertoDemo);
    expect(fila.empresa.estadoPresupuesto, 'APROBADO');
  });

  test('desdeJson con un responsable sin ejercicio trae sus áreas y los '
      'datos del ejercicio en null', () {
    // Act
    final fila = EmpresaConAcceso.desdeJson(_delResponsable);

    // Assert
    expect(fila.empresa.rol, 'Responsable de área');
    expect(fila.empresa.permisos, {'presupuesto.ver', 'tablero.ver'});
    expect(fila.empresa.areas, ['area-ti']);
    expect(fila.empresa.ejercicioActual, isNull);
    expect(fila.empresa.mesAbierto, isNull);
    expect(fila.empresa.estadoPresupuesto, isNull);
  });
}
